import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

class ExportService {
  /// Converts 0-based column index to Excel column letters (0 -> A, 26 -> AA).
  static String colLetter(int index) {
    var n = index;
    var result = '';
    while (n >= 0) {
      result = String.fromCharCode((n % 26) + 65) + result;
      n = (n ~/ 26) - 1;
    }
    return result;
  }

  /// Generates .xlsx bytes with REAL Excel formulas so any edit in Excel updates live.
  static Uint8List buildExcelBytes(AppState state) {
    final excel = xl.Excel.createExcel();
    final sheet = excel['Sheet1'];
    final categories = state.categories;
    final settings = state.settings;

    // Determine max rows across categories (minimum 10 so template has room)
    int maxRows = 10;
    for (final c in categories) {
      if (c.rows.length > maxRows) maxRows = c.rows.length;
    }

    final totalRowIdx0 = 2 + maxRows; // 0-based row index for Total row
    final totalRow1 = totalRowIdx0 + 1; // 1-based Excel row number
    final avgRowIdx0 = totalRowIdx0 + 1;

    final headerStyle = xl.CellStyle(
      bold: true,
      horizontalAlign: xl.HorizontalAlign.Center,
      backgroundColorHex: xl.ExcelColor.fromHexString('#1D6F42'),
      fontColorHex: xl.ExcelColor.fromHexString('#FFFFFF'),
    );
    final subHeaderStyle = xl.CellStyle(
      bold: true,
      horizontalAlign: xl.HorizontalAlign.Center,
      backgroundColorHex: xl.ExcelColor.fromHexString('#E8F5E9'),
    );
    final totalStyle = xl.CellStyle(
      bold: true,
      backgroundColorHex: xl.ExcelColor.fromHexString('#F1F8E9'),
    );

    // Track each category's total Cts & Amt cell coordinates for the Grand Summary
    final List<({String name, String ctsCell, String amtCell})> summaryRefs = [];

    for (int catIdx = 0; catIdx < categories.length; catIdx++) {
      final cat = categories[catIdx];
      // Each block is 17 columns wide + 1 blank separator column = 18 columns stride
      final baseCol = catIdx * 18;

      // Row 0 (Excel Row 1): Merged Category Header
      final hStart = xl.CellIndex.indexByColumnRow(columnIndex: baseCol, rowIndex: 0);
      final hEnd = xl.CellIndex.indexByColumnRow(columnIndex: baseCol + 15, rowIndex: 0);
      sheet.merge(hStart, hEnd);
      final hCell = sheet.cell(hStart);
      hCell.value = xl.TextCellValue(cat.name);
      hCell.cellStyle = headerStyle;

      // Row 1 (Excel Row 2): Sub-Headers
      final headers = [
        'Sr',
        'Cts', settings.currencySymbol, 'Amt', // Lot 1 (base+1..3)
        'Cts', settings.currencySymbol, 'Amt', // Lot 2 (base+4..6)
        'Cts', settings.currencySymbol, 'Amt', // Lot 3 (base+7..9)
        'Cts', settings.currencySymbol, 'Amt', // Lot 4 (base+10..12)
        'Total Cts', 'Avg ${settings.currencySymbol}', 'Total Amt', '%', // base+13..16
      ];
      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: baseCol + i, rowIndex: 1),
        );
        cell.value = xl.TextCellValue(headers[i]);
        cell.cellStyle = subHeaderStyle;
      }

      // Column letters for this block
      final l1Cts = colLetter(baseCol + 1);
      final l1Rs = colLetter(baseCol + 2);
      final l1Amt = colLetter(baseCol + 3);
      final l2Cts = colLetter(baseCol + 4);
      final l2Rs = colLetter(baseCol + 5);
      final l2Amt = colLetter(baseCol + 6);
      final l3Cts = colLetter(baseCol + 7);
      final l3Rs = colLetter(baseCol + 8);
      final l3Amt = colLetter(baseCol + 9);
      final l4Cts = colLetter(baseCol + 10);
      final l4Rs = colLetter(baseCol + 11);
      final l4Amt = colLetter(baseCol + 12);
      final totCtsCol = colLetter(baseCol + 13);
      final totAmtCol = colLetter(baseCol + 15);

      // Data Rows
      for (int r = 0; r < maxRows; r++) {
        final rowIdx0 = 2 + r;
        final row1 = rowIdx0 + 1;
        final rowData = r < cat.rows.length ? cat.rows[r] : null;

        // Sr No
        sheet
            .cell(xl.CellIndex.indexByColumnRow(
                columnIndex: baseCol, rowIndex: rowIdx0))
            .value = xl.IntCellValue(r + 1);

        // Lot 1..4 Inputs & Amt Formula
        final lots = [
          rowData?.lot1,
          rowData?.lot2,
          rowData?.lot3,
          rowData?.lot4,
        ];
        final lotCols = [
          (l1Cts, l1Rs, baseCol + 1),
          (l2Cts, l2Rs, baseCol + 4),
          (l3Cts, l3Rs, baseCol + 7),
          (l4Cts, l4Rs, baseCol + 10),
        ];

        for (int li = 0; li < 4; li++) {
          final lData = lots[li];
          final (cLet, rLet, cIdx) = lotCols[li];
          if (lData != null && (lData.cts != 0.0 || lData.amt != 0.0)) {
            sheet
                .cell(xl.CellIndex.indexByColumnRow(
                    columnIndex: cIdx, rowIndex: rowIdx0))
                .value = xl.DoubleCellValue(lData.cts);
            sheet
                .cell(xl.CellIndex.indexByColumnRow(
                    columnIndex: cIdx + 1, rowIndex: rowIdx0))
                .value = xl.DoubleCellValue(lData.effectiveRs);
          }
          // Amt formula: =IFERROR(Cts*Rs, 0)
          sheet
              .cell(xl.CellIndex.indexByColumnRow(
                  columnIndex: cIdx + 2, rowIndex: rowIdx0))
              .value = xl.FormulaCellValue('IFERROR($cLet$row1*$rLet$row1,0)');
        }

        // Row Total Cts: =B3+E3+H3+K3
        sheet
            .cell(xl.CellIndex.indexByColumnRow(
                columnIndex: baseCol + 13, rowIndex: rowIdx0))
            .value = xl.FormulaCellValue(
                '$l1Cts$row1+$l2Cts$row1+$l3Cts$row1+$l4Cts$row1');

        // Row Avg Rs: =IFERROR(P3/N3, 0)
        sheet
            .cell(xl.CellIndex.indexByColumnRow(
                columnIndex: baseCol + 14, rowIndex: rowIdx0))
            .value = xl.FormulaCellValue(
                'IFERROR($totAmtCol$row1/$totCtsCol$row1,0)');

        // Row Total Amt: =D3+G3+J3+M3
        sheet
            .cell(xl.CellIndex.indexByColumnRow(
                columnIndex: baseCol + 15, rowIndex: rowIdx0))
            .value = xl.FormulaCellValue(
                '$l1Amt$row1+$l2Amt$row1+$l3Amt$row1+$l4Amt$row1');

        // Row %: =IFERROR(N3/$N$TotalRow, 0)
        sheet
            .cell(xl.CellIndex.indexByColumnRow(
                columnIndex: baseCol + 16, rowIndex: rowIdx0))
            .value = xl.FormulaCellValue(
                'IFERROR($totCtsCol$row1/\$$totCtsCol\$$totalRow1,0)');
      }

      // Total Row (Row 48 equivalent)
      sheet
          .cell(xl.CellIndex.indexByColumnRow(
              columnIndex: baseCol, rowIndex: totalRowIdx0))
          .value = xl.TextCellValue('TOTAL');

      final sumCols = [1, 3, 4, 6, 7, 9, 10, 12, 13, 15];
      for (final offset in sumCols) {
        final col = colLetter(baseCol + offset);
        final cell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + offset, rowIndex: totalRowIdx0));
        cell.value = xl.FormulaCellValue('SUM(${col}3:$col${totalRow1 - 1})');
        cell.cellStyle = totalStyle;
      }
      // Block Total Avg Rate
      final avgTotCell = sheet.cell(xl.CellIndex.indexByColumnRow(
          columnIndex: baseCol + 14, rowIndex: totalRowIdx0));
      avgTotCell.value = xl.FormulaCellValue(
          'IFERROR($totAmtCol$totalRow1/$totCtsCol$totalRow1,0)');
      avgTotCell.cellStyle = totalStyle;

      // Avg Row (Row 49 equivalent)
      sheet
          .cell(xl.CellIndex.indexByColumnRow(
              columnIndex: baseCol, rowIndex: avgRowIdx0))
          .value = xl.TextCellValue('AVG');

      final amtOffsets = [(1, 3), (4, 6), (7, 9), (10, 12), (13, 15)];
      for (final (cOff, aOff) in amtOffsets) {
        final cLet = colLetter(baseCol + cOff);
        final aLet = colLetter(baseCol + aOff);
        final cell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + aOff, rowIndex: avgRowIdx0));
        cell.value = xl.FormulaCellValue(
            'IFERROR($aLet$totalRow1/$cLet$totalRow1,0)');
        cell.cellStyle = totalStyle;
      }

      summaryRefs.add((
        name: cat.name,
        ctsCell: '$totCtsCol$totalRow1',
        amtCell: '$totAmtCol$totalRow1',
      ));
    }

    // Grand Summary Table below (starting 3 rows after Avg Row)
    final sumStart0 = avgRowIdx0 + 3;
    final sumTitle = ['Size', 'Total Cts', 'Avg Rate', 'Total Amt', '% Share'];
    for (int i = 0; i < sumTitle.length; i++) {
      final cell = sheet.cell(xl.CellIndex.indexByColumnRow(
          columnIndex: 4 + i, rowIndex: sumStart0));
      cell.value = xl.TextCellValue(sumTitle[i]);
      cell.cellStyle = headerStyle;
    }

    final firstSumRow1 = sumStart0 + 2; // 1-based first category row
    final lastSumRow1 = firstSumRow1 + summaryRefs.length - 1;
    final grandRow0 = sumStart0 + 1 + summaryRefs.length;
    final grandRow1 = grandRow0 + 1;

    for (int i = 0; i < summaryRefs.length; i++) {
      final r0 = sumStart0 + 1 + i;
      final r1 = r0 + 1;
      final ref = summaryRefs[i];

      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: r0))
          .value = xl.TextCellValue(ref.name);
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: r0))
          .value = xl.FormulaCellValue(ref.ctsCell);
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: r0))
          .value = xl.FormulaCellValue('IFERROR(H$r1/F$r1,0)');
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: r0))
          .value = xl.FormulaCellValue(ref.amtCell);
      sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: r0))
          .value = xl.FormulaCellValue('IFERROR(F$r1/\$F\$$grandRow1,0)');
    }

    // Grand Total Row
    final gLbl = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: grandRow0));
    gLbl.value = xl.TextCellValue('GRAND TOTAL');
    gLbl.cellStyle = totalStyle;

    final gCts = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: grandRow0));
    gCts.value = xl.FormulaCellValue('SUM(F$firstSumRow1:F$lastSumRow1)');
    gCts.cellStyle = totalStyle;

    final gAvg = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: grandRow0));
    gAvg.value = xl.FormulaCellValue('IFERROR(H$grandRow1/F$grandRow1,0)');
    gAvg.cellStyle = totalStyle;

    final gAmt = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: grandRow0));
    gAmt.value = xl.FormulaCellValue('SUM(H$firstSumRow1:H$lastSumRow1)');
    gAmt.cellStyle = totalStyle;

    final gPct = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: grandRow0));
    gPct.value = xl.FormulaCellValue('SUM(I$firstSumRow1:I$lastSumRow1)');
    gPct.cellStyle = totalStyle;

    final bytes = excel.encode();
    return Uint8List.fromList(bytes ?? []);
  }

  static Future<String> exportExcel(AppState state) async {
    final bytes = buildExcelBytes(state);
    final dir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final filePath = '${dir.path}/Lot_Calculation_$ts.xlsx';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        subject: 'Diamond Lot Calculation (With Live Formulas)',
      ),
    );
    return filePath;
  }

  static Future<Uint8List> buildPdfBytes(AppState state) async {
    final settings = state.settings;
    pw.Font? regularFont;
    pw.Font? boldFont;
    try {
      regularFont = await PdfGoogleFonts.notoSansRegular();
      boldFont = await PdfGoogleFonts.notoSansBold();
    } catch (_) {
      // Offline fallback if font cannot be fetched
    }

    final doc = pw.Document(
      theme: (regularFont != null && boldFont != null)
          ? pw.ThemeData.withFont(base: regularFont, bold: boldFont)
          : null,
    );
    final grandCts = state.grandTotalCts;

    String pdfText(String text) =>
        regularFont != null ? text : text.replaceAll('₹', 'Rs.');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Lot Valuation & Assortment Report',
                style:
                    pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
              ),
              pw.Text(
                AppFormatters.formatDateTime(DateTime.now()),
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Grand Summary',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            headers: ['Size', 'Total Cts', 'Avg Rate', 'Total Amt', '% Share'],
            data: [
              ...state.categories.map((c) {
                final share = grandCts == 0 ? 0.0 : c.totalCts / grandCts;
                return [
                  c.name,
                  AppFormatters.formatCts(c.totalCts, settings),
                  pdfText(AppFormatters.formatRate(c.avgRs, settings)),
                  pdfText(AppFormatters.formatAmt(c.totalAmt, settings)),
                  AppFormatters.formatPercent(share),
                ];
              }),
              [
                'GRAND TOTAL',
                AppFormatters.formatCts(grandCts, settings),
                pdfText(AppFormatters.formatRate(state.grandAvgRs, settings)),
                pdfText(AppFormatters.formatAmt(state.grandTotalAmt, settings)),
                '100.00%',
              ],
            ],
          ),
          pw.SizedBox(height: 16),
          ...state.categories.expand((cat) {
            final nonZeroRows = cat.rows
                .where((r) => r.totalCts != 0.0 || r.totalAmt != 0.0)
                .toList();
            if (nonZeroRows.isEmpty) return <pw.Widget>[];
            return [
              pw.Text(
                'Category: ${cat.name}',
                style:
                    pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
              ),
              pw.SizedBox(height: 6),
              pw.TableHelper.fromTextArray(
                headerStyle:
                    pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
                cellStyle: const pw.TextStyle(fontSize: 9),
                headers: [
                  'Sr',
                  settings.lot1Name,
                  settings.lot2Name,
                  settings.lot3Name,
                  settings.lot4Name,
                  'Total Cts',
                  'Avg Rate',
                  'Total Amt',
                ],
                data: [
                  ...nonZeroRows.map((r) => [
                        '${r.srNo}',
                        pdfText(
                            '${AppFormatters.formatCts(r.lot1.cts, settings)} (${AppFormatters.formatAmt(r.lot1.amt, settings)})'),
                        pdfText(
                            '${AppFormatters.formatCts(r.lot2.cts, settings)} (${AppFormatters.formatAmt(r.lot2.amt, settings)})'),
                        pdfText(
                            '${AppFormatters.formatCts(r.lot3.cts, settings)} (${AppFormatters.formatAmt(r.lot3.amt, settings)})'),
                        pdfText(
                            '${AppFormatters.formatCts(r.lot4.cts, settings)} (${AppFormatters.formatAmt(r.lot4.amt, settings)})'),
                        AppFormatters.formatCts(r.totalCts, settings),
                        pdfText(AppFormatters.formatRate(r.avgRs, settings)),
                        pdfText(AppFormatters.formatAmt(r.totalAmt, settings)),
                      ]),
                  [
                    'TOT',
                    AppFormatters.formatCts(cat.sumLotCts(1), settings),
                    AppFormatters.formatCts(cat.sumLotCts(2), settings),
                    AppFormatters.formatCts(cat.sumLotCts(3), settings),
                    AppFormatters.formatCts(cat.sumLotCts(4), settings),
                    AppFormatters.formatCts(cat.totalCts, settings),
                    pdfText(AppFormatters.formatRate(cat.avgRs, settings)),
                    pdfText(AppFormatters.formatAmt(cat.totalAmt, settings)),
                  ],
                ],
              ),
              pw.SizedBox(height: 14),
            ];
          }),
        ],
      ),
    );

    return doc.save();
  }

  static Future<String> sharePdf(AppState state) async {
    final bytes = await buildPdfBytes(state);
    final dir = await getApplicationDocumentsDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final filePath = '${dir.path}/Lot_Report_$ts.pdf';
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        subject: 'Diamond Lot Valuation Report (PDF)',
      ),
    );
    return filePath;
  }

  static Future<void> exportPdf(AppState state) async {
    final bytes = await buildPdfBytes(state);
    await Printing.layoutPdf(
      onLayout: (format) async => bytes,
      name: 'Lot_Calculation_Report.pdf',
    );
  }
}
