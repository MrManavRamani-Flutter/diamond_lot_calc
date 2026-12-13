import 'package:excel/excel.dart' as xl;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:excel_app_cal/main.dart';
import 'package:excel_app_cal/models/lot_models.dart';
import 'package:excel_app_cal/services/export_service.dart';
import 'package:excel_app_cal/state/app_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Sample data matches S Thesiya 13 (1).xlsx totals & formulas', () async {
    final state = AppState();
    await state.init();

    expect(state.categories.length, 3);
    expect(state.grandTotalCts, closeTo(771.73, 0.001));
    expect(state.grandTotalAmt, closeTo(11145100.33, 0.01));
    expect(state.grandAvgRs, closeTo(14441.709, 0.01));

    final catMinus2 = state.categories[0];
    final row1 = catMinus2.rows[0];

    // Test Lot 3 (+ Add) & Undo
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

    // Re-add Lot 3 for net calculation check
    await state.addToLot3(
      categoryId: catMinus2.id,
      rowId: row1.id,
      cts: 10.0,
      rs: 12000.0,
    );

    // Test Lot 4 (- Remove)
    await state.removeFromLot4(
      categoryId: catMinus2.id,
      rowId: row1.id,
      cts: 5.0,
      rs: 12000.0,
    );
    expect(row1.lot4.cts, closeTo(-5.0, 0.001));
    expect(row1.lot4.amt, closeTo(-60000.0, 0.01));
    expect(state.history.first.action, HistoryAction.remove);

    // Net row1 Cts should be 200.53 + 10 - 5 = 205.53
    expect(row1.totalCts, closeTo(205.53, 0.001));

    // Test Excel Export with live formulas & Import round-trip
    final bytes = ExportService.buildExcelBytes(state);
    expect(bytes, isNotEmpty);
    final decoded = xl.Excel.decodeBytes(bytes);
    final sheet = decoded['Sheet1'];
    final amtCell = sheet.cell(xl.CellIndex.indexByString('D3')).value;
    expect(amtCell, isA<xl.FormulaCellValue>());

    final imported = ExportService.parseExcelBytes(bytes);
    expect(imported.length, 3);
    expect(imported[0].name, '-2');
  });

  testWidgets('ExcelLotApp renders cleanly without errors', (tester) async {
    await tester.pumpWidget(const ExcelLotApp());
    await tester.pump(const Duration(milliseconds: 1200));
    await tester.pumpAndSettle();

    expect(find.text('Diamond Lot Calc'), findsOneWidget);
    expect(find.text('Grand Summary (All Sizes)'), findsOneWidget);
    // All 3 size categories should be rendered on the scrollable sheet
    expect(find.text('-2'), findsWidgets);
    expect(find.text('-6.5'), findsWidgets);
    expect(find.text('+6.5-9'), findsWidgets);
  });
}
