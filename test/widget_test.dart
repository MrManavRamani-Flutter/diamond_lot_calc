import 'dart:io';
import 'dart:typed_data';
import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:excel_app_cal/main.dart';
import 'package:excel_app_cal/models/lot_models.dart';
import 'package:excel_app_cal/services/excel_service.dart';
import 'package:excel_app_cal/state/app_state.dart';
import 'package:excel_app_cal/utils/formatters.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Starts with 3 blank tables (-2, -6.5, +6.5-9) and handles Lot 1/3/4 + Undo',
      () async {
    final state = AppState();
    await state.init();

    expect(state.categories.length, 3);
    expect(state.categories[0].name, '-2');
    expect(state.categories[1].name, '-6.5');
    expect(state.categories[2].name, '+6.5-9');
    expect(state.grandTotalCts, 0.0);
    expect(state.grandTotalAmt, 0.0);

    final catMinus2 = state.categories[0];
    final row1 = catMinus2.rows[0];

    // Lot 1 Entry
    await state.updateDirectLot(
      categoryId: catMinus2.id,
      rowId: row1.id,
      lotIndex: 1,
      cts: 200.53,
      rs: 10000.0,
    );
    expect(row1.lot1.amt, closeTo(2005300.0, 0.01));

    // Lot 3 (+ Add) & Undo
    await state.addToLot3(
      categoryId: catMinus2.id,
      rowId: row1.id,
      cts: 10.0,
      rs: 12000.0,
    );
    expect(row1.lot3.cts, closeTo(10.0, 0.001));
    expect(row1.lot3.amt, closeTo(120000.0, 0.01));
    final addEntry = state.history.first;
    expect(addEntry.action, HistoryAction.add);
    expect(addEntry.canUndo, isTrue);

    final undone = await state.undoHistoryEntry(addEntry);
    expect(undone, isTrue);
    expect(row1.lot3.cts, closeTo(0.0, 0.001));
    expect(state.history.first.action, HistoryAction.undo);

    // Re-add Lot 3 & test Lot 4 (- Remove)
    await state.addToLot3(
      categoryId: catMinus2.id,
      rowId: row1.id,
      cts: 10.0,
      rs: 12000.0,
    );
    await state.removeFromLot4(
      categoryId: catMinus2.id,
      rowId: row1.id,
      cts: 5.0,
      rs: 12000.0,
    );
    expect(row1.lot4.cts, closeTo(-5.0, 0.001));
    expect(row1.lot4.amt, closeTo(-60000.0, 0.01));
    expect(row1.totalCts, closeTo(205.53, 0.001));

    // Test Row Delete & Undo restore
    await state.deleteRow(catMinus2.id, row1.id);
    expect(catMinus2.rows.length, 9);
    final delEntry = state.history.first;
    expect(delEntry.action, HistoryAction.rowDelete);
    expect(delEntry.canUndo, isTrue);

    final rowRestored = await state.undoHistoryEntry(delEntry);
    expect(rowRestored, isTrue);
    expect(catMinus2.rows.length, 10);
    expect(catMinus2.rows[0].totalCts, closeTo(205.53, 0.001));

    // Test Multi-Sheet creation, duplicate, & switching
    await state.createSheet('Kapan 101');
    expect(state.sheets.length, 2);
    expect(state.activeSheet.name, 'Kapan 101');
    expect(state.grandTotalCts, 0.0);

    await state.switchSheet(0);
    expect(state.activeSheet.name, 'Main Sheet');
    expect(state.grandTotalCts, closeTo(205.53, 0.001));

    await state.duplicateSheet(state.sheets[0].id);
    expect(state.sheets.length, 3);
    expect(state.activeSheet.name, 'Main Sheet (Copy)');
    expect(state.grandTotalCts, closeTo(205.53, 0.001));

    // Test Category Delete & Undo restore
    await state.deleteCategory(state.categories[1].id);
    expect(state.categories.length, 2);
    final catDelEntry = state.history.first;
    expect(catDelEntry.action, HistoryAction.categoryDelete);
    expect(catDelEntry.canUndo, isTrue);

    final catRestored = await state.undoHistoryEntry(catDelEntry);
    expect(catRestored, isTrue);
    expect(state.categories.length, 3);
    expect(state.categories[1].name, '-6.5');
  });

  testWidgets('ExcelLotApp renders cleanly without errors', (tester) async {
    await tester.pumpWidget(const ExcelLotApp());
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(find.text('Diamond Lot Calculator'), findsOneWidget);
    expect(find.text('Grand Summary (All Sizes)'), findsOneWidget);
    expect(find.text('-2'), findsWidgets);
    expect(find.text('-6.5'), findsWidgets);
    expect(find.text('+6.5-9'), findsWidgets);
  });

  test('Imports real S Thesiya 13 (1).xlsx and round-trips export -> re-import cleanly',
      () async {
    final file = File('S Thesiya 13 (1).xlsx');
    expect(file.existsSync(), isTrue);

    final rawBytes = await file.readAsBytes();
    final parsed = ExcelService.parseExcelBytes(rawBytes);
    expect(parsed.length, 3);
    expect(parsed[0].name, '-2');
    expect(parsed[1].name, '-6.5');
    expect(parsed[2].name, '+6.5');

    final state = AppState();
    await state.init();
    await state.importCategories(parsed, 'S Thesiya 13 (1).xlsx');

    expect(state.grandTotalCts, closeTo(771.73, 0.001));
    expect(state.grandTotalAmt, closeTo(11145100.33, 0.01));
    expect(state.grandAvgRs, closeTo(14441.709, 0.01));

    // Export with formulas & number formats
    final exportedBytes = ExcelService.buildExcelBytes(state);
    final decoded = xl.Excel.decodeBytes(exportedBytes);
    expect(
      decoded['Sheet1'].cell(xl.CellIndex.indexByString('D3')).value,
      isA<xl.FormulaCellValue>(),
    );

    // Re-import exported file and verify 100% identical values
    final reImported = ExcelService.parseExcelBytes(exportedBytes);
    expect(reImported.length, 3);
    final reCts = reImported.fold(0.0, (s, c) => s + c.totalCts);
    final reAmt = reImported.fold(0.0, (s, c) => s + c.totalAmt);
    expect(reCts, closeTo(771.73, 0.001));
    expect(reAmt, closeTo(11145100.33, 0.01));

    // Verify offline NotoSans PDF generation succeeds
    final pdfBytes = await ExcelService.buildPdfBytes(state);
    expect(pdfBytes.length, greaterThan(1000));
  });

  test('Regression checks: deleteSheet reset, Undo safety, Excel <5 rows, -0.0 formatter', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.init();

    // 1. Multi-sheet deleteSheet index shift & last-sheet blank reset
    await state.createSheet('Kapan 1');
    await state.createSheet('Kapan 2');
    expect(state.sheets.length, 3);
    expect(state.activeSheet.name, 'Kapan 2');
    await state.deleteSheet(state.sheets.first.id);
    expect(state.sheets.length, 2);
    expect(state.activeSheet.name, 'Kapan 2');

    while (state.sheets.length > 1) {
      await state.deleteSheet(state.sheets.first.id);
    }
    await state.deleteSheet(state.sheets.first.id);
    expect(state.sheets.length, 1);
    expect(state.activeSheet.name, 'Main Sheet');
    expect(state.categories.length, 3);
    expect(state.grandTotalCts, 0.0);

    // 2. addToLot3 with 0 cts must not create no-op history
    final cat = state.categories.first;
    final row = cat.rows.first;
    await state.addToLot3(categoryId: cat.id, rowId: row.id, cts: 0.0, rs: 500.0);
    expect(state.history.isEmpty, isTrue);

    // 3. Direct update supersedes older incremental +/- undo entries
    await state.addToLot3(categoryId: cat.id, rowId: row.id, cts: 5.0, rs: 100.0);
    final addEntry = state.history.first;
    expect(addEntry.canUndo, isTrue);
    await state.updateDirectLot(
      categoryId: cat.id,
      rowId: row.id,
      lotIndex: 3,
      cts: 20.0,
      rs: 150.0,
    );
    expect(addEntry.canUndo, isFalse);

    // 4. Formatter normalizes -0.0
    expect(AppFormatters.formatCts(-0.0, state.settings), '0.00');
    expect(AppFormatters.formatRate(-0.0, state.settings), '₹0');
    expect(AppFormatters.formatAmt(-0.0, state.settings), '₹0');

    // 5. Excel import with < 5 rows must not throw ArgumentError
    final tinyExcel = xl.Excel.createExcel();
    final sh = tinyExcel['Sheet1'];
    sh.cell(xl.CellIndex.indexByString('A1')).value = xl.TextCellValue('-2');
    sh.cell(xl.CellIndex.indexByString('A2')).value = xl.TextCellValue('Sr');
    sh.cell(xl.CellIndex.indexByString('B2')).value = xl.TextCellValue('Cts');
    sh.cell(xl.CellIndex.indexByString('A3')).value = xl.IntCellValue(1);
    sh.cell(xl.CellIndex.indexByString('B3')).value = xl.DoubleCellValue(2.5);
    sh.cell(xl.CellIndex.indexByString('C3')).value = xl.DoubleCellValue(1000);
    final tinyParsed = ExcelService.parseExcelBytes(
      Uint8List.fromList(tinyExcel.encode()!),
    );
    expect(tinyParsed.length, 1);
    expect(tinyParsed.first.rows.length, 1);
    expect(tinyParsed.first.totalCts, closeTo(2.5, 0.001));
  });
}
