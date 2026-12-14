import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:excel/excel.dart' as xl;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

class ExcelService {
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

  /// Sanitizes `xl/styles.xml` so `excel` package doesn't crash on Excel files with `numFmtId < 164`.
  static Uint8List _sanitizeXlsxBytes(Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final outArchive = Archive();
      bool modified = false;

      for (final file in archive) {
        if (file.name == 'xl/styles.xml' && file.isFile) {
          final xmlStr = utf8.decode(file.content as List<int>);
          final cleaned = xmlStr.replaceAllMapped(
            RegExp(r'<numFmt\s+numFmtId="(\d+)"[^>]*/>'),
            (m) {
              final id = int.tryParse(m.group(1) ?? '164') ?? 164;
              return id < 164 ? '' : m.group(0)!;
            },
          );
          if (cleaned != xmlStr) {
            modified = true;
            final newBytes = utf8.encode(cleaned);
            outArchive.addFile(
              ArchiveFile(file.name, newBytes.length, newBytes),
            );
            continue;
          }
        }
        outArchive.addFile(file);
      }

      if (!modified) return bytes;
      final encoded = ZipEncoder().encode(outArchive);
      return encoded != null ? Uint8List.fromList(encoded) : bytes;
    } catch (_) {
      return bytes;
    }
  }

  /// Parses .xlsx files (both `S Thesiya 13 (1).xlsx` and app-exported .xlsx).
  static List<SizeCategory> parseExcelBytes(Uint8List bytes) {
    final safeBytes = _sanitizeXlsxBytes(bytes);
    final decoded = xl.Excel.decodeBytes(safeBytes);
    if (decoded.tables.isEmpty) return [];
    final sheet = decoded.tables.values.first;
    if (sheet.maxRows < 3) return [];

    double? readNum(int col, int row) {
      if (row >= sheet.maxRows || col >= sheet.maxColumns) return null;
      final val = sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row))
          .value;
      if (val == null) return null;
      double? parsed;
      if (val is xl.DoubleCellValue) {
        parsed = val.value;
      } else if (val is xl.IntCellValue) {
        parsed = val.value.toDouble();
      } else if (val is xl.TextCellValue) {
        parsed =
            double.tryParse((val.value.text ?? '').replaceAll(',', '').trim());
      } else if (val is xl.FormulaCellValue) {
        parsed = double.tryParse(val.formula.replaceAll(',', '').trim());
      }
      if (parsed == null || !parsed.isFinite) return null;
      return parsed;
    }

    String? readText(int col, int row) {
      if (row >= sheet.maxRows || col >= sheet.maxColumns) return null;
      final val = sheet
          .cell(xl.CellIndex.indexByColumnRow(columnIndex: col, rowIndex: row))
          .value;
      if (val == null) return null;
      if (val is xl.TextCellValue) return val.value.text?.trim();
      if (val is xl.IntCellValue) return val.value.toString();
      if (val is xl.DoubleCellValue) return val.value.toString();
      return val.toString().trim();
    }

    final List<SizeCategory> result = [];
    // Detect each category block in Row 0 (18-column stride: A=0, S=18, AK=36, ...)
    for (int baseCol = 0; baseCol < sheet.maxColumns; baseCol += 18) {
      final header = readText(baseCol, 0);
      if (header == null || header.isEmpty) continue;

      // Verify Row 1 has 'Cts' at baseCol + 1 (sanity check)
      final firstCtsHeader = (readText(baseCol + 1, 1) ?? '').toLowerCase();
      if (firstCtsHeader != 'cts') continue;

      final List<SheetRowData> rows = [];
      for (int r = 2; r < sheet.maxRows; r++) {
        final srText = (readText(baseCol, r) ?? '').toUpperCase();
        if (srText == 'TOT' || srText == 'TOTAL' || srText == 'AVG') break;
        final srNum = readNum(baseCol, r)?.toInt();
        if (srNum == null) {
          // Stop if this is a totals/blank summary separator row when we already have rows
          // and the row has no Sr number; skip only if it's an empty spacer before data.
          final hasLotData = [1, 4, 7, 10]
              .any((off) => (readNum(baseCol + off, r) ?? 0.0) != 0.0);
          if (!hasLotData) continue;
          break;
        }

        SubLotData readLot(int cOffset) {
          final cts = readNum(baseCol + cOffset, r) ?? 0.0;
          final rs = readNum(baseCol + cOffset + 1, r) ?? 0.0;
          final rawAmt = readNum(baseCol + cOffset + 2, r);
          final amt = (cts == 0.0 && rawAmt != null) ? rawAmt : (cts * rs);
          return SubLotData(
            cts: cts,
            rs: rs,
            amt: amt.isFinite ? amt : 0.0,
          );
        }

        final l1 = readLot(1);
        final l2 = readLot(4);
        final l3 = readLot(7);
        final l4 = readLot(10);
        rows.add(
          SheetRowData(
            id: 'imp_${baseCol}_r$r',
            srNo: srNum,
            lot1: l1,
            lot2: l2,
            lot3: l3,
            lot4: l4,
          ),
        );
      }

      if (rows.isEmpty) continue;

      // Trim trailing blank rows while keeping up to 5 rows safely even if rows.length < 5
      final lastNonEmpty = rows.lastIndexWhere(
        (r) =>
            r.lot1.cts != 0 ||
            r.lot2.cts != 0 ||
            r.lot3.cts != 0 ||
            r.lot4.cts != 0,
      );
      final minKeep = rows.length < 5 ? rows.length : 5;
      final keepCount = (lastNonEmpty + 4).clamp(minKeep, rows.length);
      final trimmed = rows.take(keepCount).toList();

      result.add(
        SizeCategory(
          id: 'imp_cat_${baseCol}_${DateTime.now().microsecondsSinceEpoch}',
          name: header,
          rows: trimmed,
        ),
      );
    }
    return result;
  }

  /// Generates .xlsx bytes for the active sheet (round-trip compatible).
  static Uint8List buildExcelBytes(AppState state) {
    return buildExcelBytesForSheets(
      [state.activeSheet],
      state.settings,
      singleSheetName: 'Sheet1',
    );
  }

  static String _uniqueTabName(String raw, Set<String> used) {
    var base = raw.replaceAll(RegExp(r'[\\/*?:\[\]]'), '_').trim();
    if (base.isEmpty) base = 'Sheet';
    if (base.length > 31) base = base.substring(0, 31);
    var candidate = base;
    int n = 2;
    while (used.contains(candidate.toLowerCase())) {
      final suffix = ' ($n)';
      final maxBase = 31 - suffix.length;
      candidate =
          '${base.length > maxBase ? base.substring(0, maxBase) : base}$suffix';
      n++;
    }
    used.add(candidate.toLowerCase());
    return candidate;
  }

  /// Generates .xlsx bytes for one or more [SavedLotSheet]s (each as its own worksheet tab).
  static Uint8List buildExcelBytesForSheets(
    List<SavedLotSheet> targetSheets,
    AppSettings settings, {
    String? singleSheetName,
  }) {
    final excel = xl.Excel.createExcel();
    final usedNames = <String>{};

    for (int i = 0; i < targetSheets.length; i++) {
      final lotSheet = targetSheets[i];
      final tabName = (targetSheets.length == 1 && singleSheetName != null)
          ? singleSheetName
          : _uniqueTabName(lotSheet.name, usedNames);
      final sheet = excel[tabName];
      _populateExcelSheet(sheet, lotSheet.categories, settings);
    }

    if (targetSheets.length > 1 ||
        (targetSheets.length == 1 &&
            singleSheetName == null &&
            !usedNames.contains('sheet1'))) {
      excel.delete('Sheet1');
    }

    final bytes = excel.encode();
    return Uint8List.fromList(bytes ?? []);
  }

  static void _populateExcelSheet(
    xl.Sheet sheet,
    List<SizeCategory> categories,
    AppSettings settings,
  ) {

    int maxRows = 10;
    for (final c in categories) {
      if (c.rows.length > maxRows) maxRows = c.rows.length;
    }

    final totalRowIdx0 = 2 + maxRows;
    final totalRow1 = totalRowIdx0 + 1;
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
    final ctsFmt = settings.ctsDecimals == 3
        ? xl.NumFormat.custom(formatCode: '0.000')
        : xl.NumFormat.standard_2;
    final amtFmt = settings.rateDecimals == 2
        ? xl.NumFormat.standard_4
        : xl.NumFormat.standard_3;
    final ctsStyle = xl.CellStyle(numberFormat: ctsFmt);
    final amtStyle = xl.CellStyle(numberFormat: amtFmt);
    final pctStyle = xl.CellStyle(numberFormat: xl.NumFormat.standard_10);
    final totCtsStyle = xl.CellStyle(
      bold: true,
      backgroundColorHex: xl.ExcelColor.fromHexString('#F1F8E9'),
      numberFormat: ctsFmt,
    );
    final totAmtStyle = xl.CellStyle(
      bold: true,
      backgroundColorHex: xl.ExcelColor.fromHexString('#F1F8E9'),
      numberFormat: amtFmt,
    );
    final totPctStyle = xl.CellStyle(
      bold: true,
      backgroundColorHex: xl.ExcelColor.fromHexString('#F1F8E9'),
      numberFormat: xl.NumFormat.standard_10,
    );

    final List<({String name, String ctsCell, String amtCell})> summaryRefs = [];

    for (int catIdx = 0; catIdx < categories.length; catIdx++) {
      final cat = categories[catIdx];
      final baseCol = catIdx * 18;

      // Row 0 (Excel Row 1): Merged Category Header
      final hStart =
          xl.CellIndex.indexByColumnRow(columnIndex: baseCol, rowIndex: 0);
      final hEnd = xl.CellIndex.indexByColumnRow(
          columnIndex: baseCol + 15, rowIndex: 0);
      sheet.merge(hStart, hEnd);
      final hCell = sheet.cell(hStart);
      hCell.value = xl.TextCellValue(cat.name);
      hCell.cellStyle = headerStyle;

      // Row 1 (Excel Row 2): Sub-Headers
      final headers = [
        'Sr',
        'Cts', settings.currencySymbol, 'Amt',
        'Cts', settings.currencySymbol, 'Amt',
        'Cts', settings.currencySymbol, 'Amt',
        'Cts', settings.currencySymbol, 'Amt',
        'Total Cts', 'Avg ${settings.currencySymbol}', 'Total Amt', '%',
      ];
      for (int i = 0; i < headers.length; i++) {
        final cell = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: baseCol + i, rowIndex: 1),
        );
        cell.value = xl.TextCellValue(headers[i]);
        cell.cellStyle = subHeaderStyle;
      }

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

      for (int r = 0; r < maxRows; r++) {
        final rowIdx0 = 2 + r;
        final row1 = rowIdx0 + 1;
        final rowData = r < cat.rows.length ? cat.rows[r] : null;

        sheet
            .cell(xl.CellIndex.indexByColumnRow(
                columnIndex: baseCol, rowIndex: rowIdx0))
            .value = xl.IntCellValue(r + 1);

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
            final cCell = sheet.cell(xl.CellIndex.indexByColumnRow(
                columnIndex: cIdx, rowIndex: rowIdx0));
            cCell.value = xl.DoubleCellValue(lData.cts);
            cCell.cellStyle = ctsStyle;
            final rCell = sheet.cell(xl.CellIndex.indexByColumnRow(
                columnIndex: cIdx + 1, rowIndex: rowIdx0));
            rCell.value = xl.DoubleCellValue(lData.effectiveRs);
            rCell.cellStyle = amtStyle;
          }
          final aCell = sheet.cell(xl.CellIndex.indexByColumnRow(
              columnIndex: cIdx + 2, rowIndex: rowIdx0));
          if (lData != null && lData.cts == 0.0 && lData.amt != 0.0) {
            aCell.value = xl.DoubleCellValue(lData.amt);
          } else {
            aCell.value =
                xl.FormulaCellValue('IFERROR($cLet$row1*$rLet$row1,0)');
          }
          aCell.cellStyle = amtStyle;
        }

        final rcCell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + 13, rowIndex: rowIdx0));
        rcCell.value = xl.FormulaCellValue(
            '$l1Cts$row1+$l2Cts$row1+$l3Cts$row1+$l4Cts$row1');
        rcCell.cellStyle = ctsStyle;

        final rrCell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + 14, rowIndex: rowIdx0));
        rrCell.value = xl.FormulaCellValue(
            'IFERROR($totAmtCol$row1/$totCtsCol$row1,0)');
        rrCell.cellStyle = amtStyle;

        final raCell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + 15, rowIndex: rowIdx0));
        raCell.value = xl.FormulaCellValue(
            '$l1Amt$row1+$l2Amt$row1+$l3Amt$row1+$l4Amt$row1');
        raCell.cellStyle = amtStyle;

        final rpCell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + 16, rowIndex: rowIdx0));
        rpCell.value = xl.FormulaCellValue(
            'IFERROR($totCtsCol$row1/\$$totCtsCol\$$totalRow1,0)');
        rpCell.cellStyle = pctStyle;
      }

      // Total Row
      sheet
          .cell(xl.CellIndex.indexByColumnRow(
              columnIndex: baseCol, rowIndex: totalRowIdx0))
          .value = xl.TextCellValue('TOT');

      final sumCols = [1, 3, 4, 6, 7, 9, 10, 12, 13, 15];
      final ctsSumOffsets = {1, 4, 7, 10, 13};
      for (final offset in sumCols) {
        final col = colLetter(baseCol + offset);
        final cell = sheet.cell(xl.CellIndex.indexByColumnRow(
            columnIndex: baseCol + offset, rowIndex: totalRowIdx0));
        cell.value = xl.FormulaCellValue('SUM(${col}3:$col${totalRow1 - 1})');
        cell.cellStyle =
            ctsSumOffsets.contains(offset) ? totCtsStyle : totAmtStyle;
      }
      final avgTotCell = sheet.cell(xl.CellIndex.indexByColumnRow(
          columnIndex: baseCol + 14, rowIndex: totalRowIdx0));
      avgTotCell.value = xl.FormulaCellValue(
          'IFERROR($totAmtCol$totalRow1/$totCtsCol$totalRow1,0)');
      avgTotCell.cellStyle = totAmtStyle;

      // Avg Row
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
        cell.value =
            xl.FormulaCellValue('IFERROR($aLet$totalRow1/$cLet$totalRow1,0)');
        cell.cellStyle = totAmtStyle;
      }

      summaryRefs.add((
        name: cat.name,
        ctsCell: '$totCtsCol$totalRow1',
        amtCell: '$totAmtCol$totalRow1',
      ));
    }

    // Grand Summary Table below
    final sumStart0 = avgRowIdx0 + 3;
    final sumTitle = ['Size', 'Total Cts', 'Avg Rate', 'Total Amt', '% Share'];
    for (int i = 0; i < sumTitle.length; i++) {
      final cell = sheet.cell(xl.CellIndex.indexByColumnRow(
          columnIndex: 4 + i, rowIndex: sumStart0));
      cell.value = xl.TextCellValue(sumTitle[i]);
      cell.cellStyle = headerStyle;
    }

    final firstSumRow1 = sumStart0 + 2;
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
      final sf = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: r0));
      sf.value = xl.FormulaCellValue(ref.ctsCell);
      sf.cellStyle = ctsStyle;
      final sg = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: r0));
      sg.value = xl.FormulaCellValue('IFERROR(H$r1/F$r1,0)');
      sg.cellStyle = amtStyle;
      final sh = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: r0));
      sh.value = xl.FormulaCellValue(ref.amtCell);
      sh.cellStyle = amtStyle;
      final si = sheet.cell(
          xl.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: r0));
      si.value = xl.FormulaCellValue('IFERROR(F$r1/\$F\$$grandRow1,0)');
      si.cellStyle = pctStyle;
    }

    final gLbl = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: grandRow0));
    gLbl.value = xl.TextCellValue('GRAND TOTAL');
    gLbl.cellStyle = totalStyle;

    final gCts = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 5, rowIndex: grandRow0));
    gCts.value = summaryRefs.isEmpty
        ? const xl.DoubleCellValue(0)
        : xl.FormulaCellValue('SUM(F$firstSumRow1:F$lastSumRow1)');
    gCts.cellStyle = totCtsStyle;

    final gAvg = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 6, rowIndex: grandRow0));
    gAvg.value = xl.FormulaCellValue('IFERROR(H$grandRow1/F$grandRow1,0)');
    gAvg.cellStyle = totAmtStyle;

    final gAmt = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 7, rowIndex: grandRow0));
    gAmt.value = summaryRefs.isEmpty
        ? const xl.DoubleCellValue(0)
        : xl.FormulaCellValue('SUM(H$firstSumRow1:H$lastSumRow1)');
    gAmt.cellStyle = totAmtStyle;

    final gPct = sheet.cell(
        xl.CellIndex.indexByColumnRow(columnIndex: 8, rowIndex: grandRow0));
    gPct.value = summaryRefs.isEmpty
        ? const xl.DoubleCellValue(0)
        : xl.FormulaCellValue('SUM(I$firstSumRow1:I$lastSumRow1)');
    gPct.cellStyle = totPctStyle;
  }

  /// Cross-platform Excel Export for one or more selected sheets.
  static Future<String?> exportSheets(
    BuildContext context,
    List<SavedLotSheet> sheets,
    AppSettings settings,
  ) async {
    if (sheets.isEmpty) return null;
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null
        ? (box.localToGlobal(Offset.zero) & box.size)
        : const Rect.fromLTWH(0, 0, 100, 100);

    final bytes = buildExcelBytesForSheets(
      sheets,
      settings,
      singleSheetName: sheets.length == 1 ? 'Sheet1' : null,
    );
    final rawName = sheets.length == 1
        ? '${sheets.first.name}_Lot_Calc'
        : 'Diamond_Lots_${sheets.length}_Sheets';
    final safeName = rawName.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName = '$safeName.xlsx';

    if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Save Excel File',
        fileName: fileName,
        bytes: bytes,
      );
      if (savedUri == null) return null;
      final savedPath = savedUri.toFilePath();
      if (!File(savedPath).existsSync()) {
        await File(savedPath).writeAsBytes(bytes, flush: true);
      }
      return savedPath;
    }

    // Mobile (iOS / Android): write to temp dir and open native Share sheet
    final dir = await getTemporaryDirectory();
    final filePath = '${dir.path}/$fileName';
    await File(filePath).writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        subject: sheets.length == 1
            ? '${sheets.first.name} (.xlsx)'
            : 'Diamond Lot Calculations (${sheets.length} Sheets)',
        sharePositionOrigin: origin,
      ),
    );
    return filePath;
  }

  /// Cross-platform Excel Export for the active sheet.
  static Future<String?> exportExcel(
    BuildContext context,
    AppState state,
  ) async {
    return exportSheets(context, [state.activeSheet], state.settings);
  }

  /// Builds PDF bytes using bundled NotoSans TTF fonts so ₹ and all symbols render offline.
  static Future<Uint8List> buildPdfBytes(AppState state) async {
    final settings = state.settings;
    final regularData =
        await rootBundle.load('assets/fonts/NotoSans-Regular.ttf');
    final boldData = await rootBundle.load('assets/fonts/NotoSans-Bold.ttf');
    final regularFont = pw.Font.ttf(regularData);
    final boldFont = pw.Font.ttf(boldData);

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: regularFont, bold: boldFont),
    );
    final grandCts = state.grandTotalCts;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(20),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '${state.activeSheet.name} - Valuation Report',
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
                  AppFormatters.formatRate(c.avgRs, settings),
                  AppFormatters.formatAmt(c.totalAmt, settings),
                  AppFormatters.formatPercent(share),
                ];
              }),
              [
                'GRAND TOTAL',
                AppFormatters.formatCts(grandCts, settings),
                AppFormatters.formatRate(state.grandAvgRs, settings),
                AppFormatters.formatAmt(state.grandTotalAmt, settings),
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
                        '${AppFormatters.formatCts(r.lot1.cts, settings)} (${AppFormatters.formatAmt(r.lot1.amt, settings)})',
                        '${AppFormatters.formatCts(r.lot2.cts, settings)} (${AppFormatters.formatAmt(r.lot2.amt, settings)})',
                        '${AppFormatters.formatCts(r.lot3.cts, settings)} (${AppFormatters.formatAmt(r.lot3.amt, settings)})',
                        '${AppFormatters.formatCts(r.lot4.cts, settings)} (${AppFormatters.formatAmt(r.lot4.amt, settings)})',
                        AppFormatters.formatCts(r.totalCts, settings),
                        AppFormatters.formatRate(r.avgRs, settings),
                        AppFormatters.formatAmt(r.totalAmt, settings),
                      ]),
                  [
                    'TOT',
                    AppFormatters.formatCts(cat.sumLotCts(1), settings),
                    AppFormatters.formatCts(cat.sumLotCts(2), settings),
                    AppFormatters.formatCts(cat.sumLotCts(3), settings),
                    AppFormatters.formatCts(cat.sumLotCts(4), settings),
                    AppFormatters.formatCts(cat.totalCts, settings),
                    AppFormatters.formatRate(cat.avgRs, settings),
                    AppFormatters.formatAmt(cat.totalAmt, settings),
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

  static Future<String?> sharePdf(
    BuildContext context,
    AppState state,
  ) async {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box != null
        ? (box.localToGlobal(Offset.zero) & box.size)
        : const Rect.fromLTWH(0, 0, 100, 100);

    final bytes = await buildPdfBytes(state);
    final safeName = state.activeSheet.name
        .replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_');
    final fileName = '${safeName}_Report.pdf';

    if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      final savedUri = await FilePicker.saveFile(
        dialogTitle: 'Save PDF Report',
        fileName: fileName,
        bytes: bytes,
      );
      if (savedUri == null) return null;
      final savedPath = savedUri.toFilePath();
      if (!File(savedPath).existsSync()) {
        await File(savedPath).writeAsBytes(bytes, flush: true);
      }
      return savedPath;
    }

    final dir = await getApplicationDocumentsDirectory();
    final filePath = '${dir.path}/$fileName';
    await File(filePath).writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath)],
        subject: 'Diamond Lot Valuation Report (PDF)',
        sharePositionOrigin: origin,
      ),
    );
    return filePath;
  }
}
