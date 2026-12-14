import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:excel_app_cal/app/app.dart';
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

  test('Exports single & multi-sheet .xlsx with formulas and offline PDF', () async {
    final state = AppState();
    await state.init();

    final cat = state.categories.first;
    final row = cat.rows.first;
    await state.updateDirectLot(
      categoryId: cat.id,
      rowId: row.id,
      lotIndex: 1,
      cts: 10.5,
      rs: 2000.0,
    );

    // Single-sheet export with formulas
    final exportedBytes = ExcelService.buildExcelBytes(state);
    final decoded = xl.Excel.decodeBytes(exportedBytes);
    expect(
      decoded['Sheet1'].cell(xl.CellIndex.indexByString('D3')).value,
      isA<xl.FormulaCellValue>(),
    );

    // Multi-sheet export creates one worksheet tab per selected sheet (even if one is named 'Sheet1')
    await state.createSheet('Sheet 101');
    await state.createSheet('Sheet1');
    final multiBytes =
        ExcelService.buildExcelBytesForSheets(state.sheets, state.settings);
    final multiDecoded = xl.Excel.decodeBytes(multiBytes);
    expect(multiDecoded.tables.keys.length, 3);
    expect(multiDecoded.tables.containsKey('Sheet1'), isTrue);

    // Verify offline NotoSans PDF generation succeeds (including on empty active sheet)
    final pdfBytes = await ExcelService.buildPdfBytes(state);
    expect(pdfBytes.length, greaterThan(1000));
  });

  test('Regression checks: deleteSheet reset, Undo safety, -0.0 formatter', () async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await state.init();

    // 1. Multi-sheet deleteSheet index shift & last-sheet blank reset
    await state.createSheet('Sheet 1');
    await state.createSheet('Sheet 2');
    expect(state.sheets.length, 3);
    expect(state.activeSheet.name, 'Sheet 2');
    await state.deleteSheet(state.sheets.first.id);
    expect(state.sheets.length, 2);
    expect(state.activeSheet.name, 'Sheet 2');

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

    // 3. Direct update & updateAccumulatedLotDirect supersede older incremental +/- undo entries
    await state.addToLot3(categoryId: cat.id, rowId: row.id, cts: 5.0, rs: 100.0);
    final addEntry = state.history.first;
    expect(addEntry.canUndo, isTrue);
    await state.updateAccumulatedLotDirect(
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

    // 5. renameCategory logs HistoryAction.categoryRename
    await state.renameCategory(cat.id, '-2 Special');
    expect(state.history.first.action, HistoryAction.categoryRename);

    // 6. resetToBlank invalidates prior undo entries & updates updatedAt
    final beforeReset = state.activeSheet.updatedAt;
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await state.resetToBlank();
    expect(state.grandTotalCts, 0.0);
    expect(state.history.any((h) => h.canUndo), isFalse);
    expect(state.activeSheet.updatedAt.isAfter(beforeReset), isTrue);

    // 7. Recycle Bin: deleted row/category/sheet restores to exact original location
    await state.emptyBin();
    final sheetA = state.activeSheet;
    final cat65 = sheetA.categories[1]; // -6.5
    final row3 = cat65.rows[2]; // index 2
    await state.updateDirectLot(
      categoryId: cat65.id,
      rowId: row3.id,
      lotIndex: 1,
      cts: 42.5,
      rs: 3000.0,
    );
    await state.deleteRow(cat65.id, row3.id);
    expect(cat65.rows.length, 9);
    expect(state.bin.length, 1);
    expect(state.bin.first.type, BinItemType.row);

    // Switch to a different sheet before restoring from Bin
    await state.createSheet('Sheet B');
    expect(state.activeSheet.name, 'Sheet B');

    final rowBinItem = state.bin.first;
    final restoreErr = await state.restoreBinItem(rowBinItem);
    expect(restoreErr, isNull);
    expect(state.bin.isEmpty, isTrue);
    expect(cat65.rows.length, 10);
    expect(cat65.rows[2].lot1.cts, closeTo(42.5, 0.001));
    expect(state.activeSheet.name, 'Sheet B'); // Still on Sheet B; restored to Sheet A!

    // Delete Sheet B -> goes to Bin -> restore from Bin
    final sheetBId = state.activeSheet.id;
    await state.deleteSheet(sheetBId);
    expect(state.sheets.length, 1);
    expect(state.bin.first.type, BinItemType.sheet);
    final sheetErr = await state.restoreBinItem(state.bin.first);
    expect(sheetErr, isNull);
    expect(state.sheets.length, 2);
    expect(state.sheets.any((s) => s.id == sheetBId), isTrue);

    // 8. Pin sheet, duplicateRow, moveCategory, multi-sheet PDF, & JSON Backup/Restore
    await state.togglePinSheet(sheetBId);
    expect(state.sheets.firstWhere((s) => s.id == sheetBId).isPinned, isTrue);

    final activeCat = state.categories.first;
    final firstRow = activeCat.rows.first;
    await state.updateDirectLot(
      categoryId: activeCat.id,
      rowId: firstRow.id,
      lotIndex: 1,
      cts: 15.0,
      rs: 2500.0,
    );
    await state.duplicateRow(activeCat.id, firstRow.id);
    expect(activeCat.rows.length, 11);
    expect(activeCat.rows[1].lot1.cts, closeTo(15.0, 0.001));

    final firstCatId = state.categories[0].id;
    await state.moveCategory(firstCatId, 1);
    expect(state.categories[1].id, firstCatId);

    final multiPdf =
        await ExcelService.buildPdfBytesForSheets(state.sheets, state.settings);
    expect(multiPdf.length, greaterThan(1000));

    final backupJson = state.exportBackupJson();
    await state.resetToBlank();
    final importErr = await state.importBackupJson(backupJson);
    expect(importErr, isNull);
    expect(state.sheets.length, 2);
    expect(state.categories[1].id, firstCatId);
  });
}
