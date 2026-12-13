import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lot_models.dart';

class AppState extends ChangeNotifier {
  static const _categoriesKey = 'excel_app_cal_categories_v1';
  static const _historyKey = 'excel_app_cal_history_v1';
  static const _settingsKey = 'excel_app_cal_settings_v1';

  List<SizeCategory> _categories = [];
  List<HistoryEntry> _history = [];
  AppSettings _settings = AppSettings();
  bool _isLoaded = false;

  List<SizeCategory> get categories => _categories;
  List<HistoryEntry> get history => _history;
  AppSettings get settings => _settings;
  bool get isLoaded => _isLoaded;

  double get grandTotalCts =>
      _categories.fold(0.0, (sum, c) => sum + c.totalCts);

  double get grandTotalAmt =>
      _categories.fold(0.0, (sum, c) => sum + c.totalAmt);

  double get grandAvgRs =>
      grandTotalCts == 0.0 ? 0.0 : (grandTotalAmt / grandTotalCts);

  String _uid() =>
      '${DateTime.now().microsecondsSinceEpoch}_${_history.length}';

  Future<void> init() async {
    if (_isLoaded) return;
    final prefs = await SharedPreferences.getInstance();

    final settingsRaw = prefs.getString(_settingsKey);
    if (settingsRaw != null) {
      try {
        _settings = AppSettings.fromJson(
          jsonDecode(settingsRaw) as Map<String, dynamic>,
        );
      } catch (_) {}
    }

    final catRaw = prefs.getString(_categoriesKey);
    if (catRaw != null) {
      try {
        final decoded = jsonDecode(catRaw) as List<dynamic>;
        _categories = decoded
            .map((e) => SizeCategory.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    if (_categories.isEmpty) {
      _categories = _buildBlankCategories();
    }

    final histRaw = prefs.getString(_historyKey);
    if (histRaw != null) {
      try {
        final decoded = jsonDecode(histRaw) as List<dynamic>;
        _history = decoded
            .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _saveAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _categoriesKey,
      jsonEncode(_categories.map((c) => c.toJson()).toList()),
    );
    await prefs.setString(
      _historyKey,
      jsonEncode(_history.map((h) => h.toJson()).toList()),
    );
    await prefs.setString(_settingsKey, jsonEncode(_settings.toJson()));
  }

  void _addHistory(HistoryEntry entry) {
    _history.insert(0, entry);
  }

  SizeCategory? _findCategory(String catId) {
    for (final c in _categories) {
      if (c.id == catId) return c;
    }
    return null;
  }

  SheetRowData? _findRow(SizeCategory cat, String rowId) {
    for (final r in cat.rows) {
      if (r.id == rowId) return r;
    }
    return null;
  }

  /// Lot 1 & Lot 2: Direct Entry or Update
  Future<void> updateDirectLot({
    required String categoryId,
    required String rowId,
    required int lotIndex,
    required double cts,
    required double rs,
  }) async {
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final row = _findRow(cat, rowId);
    if (row == null) return;

    final lot = row.getLot(lotIndex);
    final oldCts = lot.cts;
    final oldRs = lot.rs;
    final oldAmt = lot.amt;
    final wasEmpty = oldCts == 0.0 && oldRs == 0.0;

    lot.cts = cts;
    lot.rs = rs;
    lot.amt = cts * rs;

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: cat.id,
        categoryName: cat.name,
        rowId: row.id,
        rowSrNo: row.srNo,
        lotIndex: lotIndex,
        lotLabel: _settings.getLotName(lotIndex),
        action: wasEmpty ? HistoryAction.entry : HistoryAction.update,
        cts: cts,
        rs: rs,
        amt: lot.amt,
        oldCts: oldCts,
        oldRs: oldRs,
        oldAmt: oldAmt,
        note: wasEmpty
            ? 'New entry'
            : 'Updated from ${oldCts.toStringAsFixed(_settings.ctsDecimals)} Cts @ ${oldRs.toStringAsFixed(_settings.rateDecimals)}',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  /// Lot 3: + Add (adds to accumulated Cts & Amt, clears input field on UI)
  Future<void> addToLot3({
    required String categoryId,
    required String rowId,
    required double cts,
    required double rs,
  }) async {
    if (cts == 0.0 && rs == 0.0) return;
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final row = _findRow(cat, rowId);
    if (row == null) return;

    final oldCts = row.lot3.cts;
    final oldRs = row.lot3.rs;
    final oldAmt = row.lot3.amt;
    final addedAmt = cts * rs;
    row.lot3.cts += cts;
    row.lot3.amt += addedAmt;
    row.lot3.rs = row.lot3.effectiveRs;

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: cat.id,
        categoryName: cat.name,
        rowId: row.id,
        rowSrNo: row.srNo,
        lotIndex: 3,
        lotLabel: _settings.getLotName(3),
        action: HistoryAction.add,
        cts: cts,
        rs: rs,
        amt: addedAmt,
        oldCts: oldCts,
        oldRs: oldRs,
        oldAmt: oldAmt,
        note:
            'Total now: ${row.lot3.cts.toStringAsFixed(_settings.ctsDecimals)} Cts',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  /// Lot 4: - Remove (subtracts from row total, clears input field on UI)
  Future<void> removeFromLot4({
    required String categoryId,
    required String rowId,
    required double cts,
    required double rs,
  }) async {
    if (cts == 0.0 && rs == 0.0) return;
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final row = _findRow(cat, rowId);
    if (row == null) return;

    final oldCts = row.lot4.cts;
    final oldRs = row.lot4.rs;
    final oldAmt = row.lot4.amt;
    final removedAmt = cts * rs;
    row.lot4.cts -= cts;
    row.lot4.amt -= removedAmt;
    row.lot4.rs = row.lot4.effectiveRs;

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: cat.id,
        categoryName: cat.name,
        rowId: row.id,
        rowSrNo: row.srNo,
        lotIndex: 4,
        lotLabel: _settings.getLotName(4),
        action: HistoryAction.remove,
        cts: -cts,
        rs: rs,
        amt: -removedAmt,
        oldCts: oldCts,
        oldRs: oldRs,
        oldAmt: oldAmt,
        note:
            'Net Lot 4: ${row.lot4.cts.toStringAsFixed(_settings.ctsDecimals)} Cts',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  /// Direct edit/reset for Lot 3 or Lot 4 if user wants to correct a value
  Future<void> updateAccumulatedLotDirect({
    required String categoryId,
    required String rowId,
    required int lotIndex,
    required double cts,
    required double rs,
  }) async {
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final row = _findRow(cat, rowId);
    if (row == null) return;

    final lot = row.getLot(lotIndex);
    final oldCts = lot.cts;
    lot.cts = cts;
    lot.rs = rs;
    lot.amt = cts * rs;

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: cat.name,
        rowSrNo: row.srNo,
        lotIndex: lotIndex,
        lotLabel: _settings.getLotName(lotIndex),
        action: HistoryAction.update,
        cts: cts,
        rs: rs,
        amt: lot.amt,
        note:
            'Manual edit from ${oldCts.toStringAsFixed(_settings.ctsDecimals)} Cts',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  Future<void> addRow(String categoryId) async {
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final nextSr =
        cat.rows.isEmpty ? 1 : (cat.rows.map((r) => r.srNo).reduce((a, b) => a > b ? a : b) + 1);
    cat.rows.add(
      SheetRowData(
        id: '${categoryId}_row_${DateTime.now().microsecondsSinceEpoch}',
        srNo: nextSr,
      ),
    );

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: cat.name,
        rowSrNo: nextSr,
        lotLabel: 'Row',
        action: HistoryAction.rowAdd,
        note: 'Added Sr. No. $nextSr',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  Future<void> deleteRow(String categoryId, String rowId) async {
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final idx = cat.rows.indexWhere((r) => r.id == rowId);
    if (idx == -1) return;
    final removed = cat.rows.removeAt(idx);
    for (int i = 0; i < cat.rows.length; i++) {
      cat.rows[i].srNo = i + 1;
    }

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: cat.name,
        rowSrNo: removed.srNo,
        lotLabel: 'Row',
        action: HistoryAction.rowDelete,
        cts: removed.totalCts,
        amt: removed.totalAmt,
        note: 'Deleted Sr. No. ${removed.srNo}',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  Future<void> addCategory(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final id = 'cat_${DateTime.now().microsecondsSinceEpoch}';
    _categories.add(
      SizeCategory(
        id: id,
        name: trimmed,
        rows: List.generate(
          5,
          (i) => SheetRowData(id: '${id}_r$i', srNo: i + 1),
        ),
      ),
    );

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: trimmed,
        lotLabel: 'Category',
        action: HistoryAction.categoryAdd,
        note: 'Created size category "$trimmed"',
      ),
    );

    notifyListeners();
    await _saveAll();
  }

  Future<void> renameCategory(String categoryId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    cat.name = trimmed;
    notifyListeners();
    await _saveAll();
  }

  Future<void> deleteCategory(String categoryId) async {
    if (_categories.length <= 1) return;
    _categories.removeWhere((c) => c.id == categoryId);
    notifyListeners();
    await _saveAll();
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _settings = newSettings;
    notifyListeners();
    await _saveAll();
  }

  Future<void> clearHistory() async {
    _history.clear();
    notifyListeners();
    await _saveAll();
  }

  Future<bool> undoHistoryEntry(HistoryEntry entry) async {
    if (!entry.canUndo) return false;
    final cat = _findCategory(entry.categoryId);
    if (cat == null) return false;
    final row = _findRow(cat, entry.rowId!);
    if (row == null) return false;

    final lot = row.getLot(entry.lotIndex!);
    if (entry.action == HistoryAction.add ||
        entry.action == HistoryAction.remove) {
      // Revert delta
      lot.cts -= entry.cts;
      lot.amt -= entry.amt;
      lot.rs = lot.effectiveRs;
    } else if (entry.oldCts != null && entry.oldRs != null && entry.oldAmt != null) {
      lot.cts = entry.oldCts!;
      lot.rs = entry.oldRs!;
      lot.amt = entry.oldAmt!;
    } else {
      return false;
    }

    entry.isUndone = true;
    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: cat.id,
        categoryName: cat.name,
        rowSrNo: row.srNo,
        lotLabel: entry.lotLabel,
        action: HistoryAction.undo,
        cts: lot.cts,
        rs: lot.effectiveRs,
        amt: lot.amt,
        note: 'Undid ${entry.action.name} on Row #${row.srNo}',
      ),
    );

    notifyListeners();
    await _saveAll();
    return true;
  }

  Future<void> importCategories(
    List<SizeCategory> imported,
    String fileName,
  ) async {
    if (imported.isEmpty) return;
    _categories = imported;
    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: 'All',
        lotLabel: 'Excel Import',
        action: HistoryAction.importExcel,
        cts: grandTotalCts,
        amt: grandTotalAmt,
        note: 'Imported "$fileName" (${imported.length} sizes)',
      ),
    );
    notifyListeners();
    await _saveAll();
  }

  Future<void> loadSampleData() async {
    _categories = _buildSampleCategories();
    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: 'All',
        lotLabel: 'System',
        action: HistoryAction.entry,
        note: 'Loaded S Thesiya 13 (1) sample data',
      ),
    );
    notifyListeners();
    await _saveAll();
  }

  Future<void> resetToBlank() async {
    _categories = _buildBlankCategories();
    notifyListeners();
    await _saveAll();
  }

  static List<SizeCategory> _buildBlankCategories() => [
        _emptyCategory('cat_minus2', '-2', 10),
        _emptyCategory('cat_minus65', '-6.5', 10),
        _emptyCategory('cat_plus65', '+6.5-9', 10),
      ];

  static SizeCategory _emptyCategory(String id, String name, int rowCount) {
    return SizeCategory(
      id: id,
      name: name,
      rows: List.generate(
        rowCount,
        (i) => SheetRowData(id: '${id}_r$i', srNo: i + 1),
      ),
    );
  }

  /// Pre-seeded with exact values from `S Thesiya 13 (1).xlsx`
  static List<SizeCategory> _buildSampleCategories() {
    final minus2Rows = List.generate(10, (i) {
      if (i == 0) {
        return SheetRowData(
          id: 'm2_r0',
          srNo: 1,
          lot1: SubLotData(cts: 100.33, rs: 10001, amt: 100.33 * 10001),
          lot2: SubLotData(cts: 100.20, rs: 15000, amt: 100.20 * 15000),
        );
      } else if (i == 1) {
        return SheetRowData(
          id: 'm2_r1',
          srNo: 2,
          lot1: SubLotData(cts: 200.20, rs: 12000, amt: 200.20 * 12000),
          lot2: SubLotData(cts: 300.30, rs: 17000, amt: 300.30 * 17000),
        );
      }
      return SheetRowData(id: 'm2_r$i', srNo: i + 1);
    });

    final minus65Rows = List.generate(10, (i) {
      if (i == 0) {
        return SheetRowData(
          id: 'm65_r0',
          srNo: 1,
          lot1: SubLotData(cts: 20.20, rs: 18000, amt: 20.20 * 18000),
        );
      }
      return SheetRowData(id: 'm65_r$i', srNo: i + 1);
    });

    final plus65Rows = List.generate(10, (i) {
      if (i == 0) {
        return SheetRowData(
          id: 'p65_r0',
          srNo: 1,
          lot1: SubLotData(cts: 30.30, rs: 16000, amt: 30.30 * 16000),
        );
      } else if (i == 1) {
        return SheetRowData(
          id: 'p65_r1',
          srNo: 2,
          lot1: SubLotData(cts: 20.20, rs: 14000, amt: 20.20 * 14000),
        );
      }
      return SheetRowData(id: 'p65_r$i', srNo: i + 1);
    });

    return [
      SizeCategory(id: 'cat_minus2', name: '-2', rows: minus2Rows),
      SizeCategory(id: 'cat_minus65', name: '-6.5', rows: minus65Rows),
      SizeCategory(id: 'cat_plus65', name: '+6.5-9', rows: plus65Rows),
    ];
  }
}

