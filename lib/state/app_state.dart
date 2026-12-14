import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/lot_models.dart';

class AppState extends ChangeNotifier {
  static const _sheetsKey = 'excel_app_cal_sheets_v2';
  static const _activeSheetIdxKey = 'excel_app_cal_active_sheet_idx_v2';
  static const _legacyCategoriesKey = 'excel_app_cal_categories_v1';
  static const _legacyHistoryKey = 'excel_app_cal_history_v1';
  static const _settingsKey = 'excel_app_cal_settings_v1';

  List<SavedLotSheet> _sheets = [];
  int _activeSheetIndex = 0;
  AppSettings _settings = AppSettings();
  bool _isLoaded = false;

  List<SavedLotSheet> get sheets => _sheets;
  int get activeSheetIndex => _activeSheetIndex;
  SavedLotSheet get activeSheet => _sheets[_activeSheetIndex];
  List<SizeCategory> get categories => activeSheet.categories;
  List<HistoryEntry> get history => activeSheet.history;
  AppSettings get settings => _settings;
  bool get isLoaded => _isLoaded;

  double get grandTotalCts =>
      categories.fold(0.0, (sum, c) => sum + c.totalCts);

  double get grandTotalAmt =>
      categories.fold(0.0, (sum, c) => sum + c.totalAmt);

  double get grandAvgRs =>
      grandTotalCts == 0.0 ? 0.0 : (grandTotalAmt / grandTotalCts);

  String _uid() =>
      '${DateTime.now().microsecondsSinceEpoch}_${history.length}';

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

    final sheetsRaw = prefs.getString(_sheetsKey);
    if (sheetsRaw != null) {
      try {
        final decoded = jsonDecode(sheetsRaw) as List<dynamic>;
        _sheets = decoded
            .map((e) => SavedLotSheet.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {}
    }

    // Migrate legacy single-sheet v1 data if present
    if (_sheets.isEmpty) {
      List<SizeCategory> legacyCats = [];
      List<HistoryEntry> legacyHist = [];
      final catRaw = prefs.getString(_legacyCategoriesKey);
      if (catRaw != null) {
        try {
          legacyCats = (jsonDecode(catRaw) as List<dynamic>)
              .map((e) => SizeCategory.fromJson(e as Map<String, dynamic>))
              .toList();
        } catch (_) {}
      }
      final histRaw = prefs.getString(_legacyHistoryKey);
      if (histRaw != null) {
        try {
          legacyHist = (jsonDecode(histRaw) as List<dynamic>)
              .map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
              .toList();
        } catch (_) {}
      }
      _sheets = [
        SavedLotSheet(
          id: 'sheet_default',
          name: 'Main Sheet',
          categories:
              legacyCats.isNotEmpty ? legacyCats : _buildBlankCategories(),
          history: legacyHist,
        ),
      ];
    }

    final savedIdx = prefs.getInt(_activeSheetIdxKey) ?? 0;
    _activeSheetIndex =
        (savedIdx >= 0 && savedIdx < _sheets.length) ? savedIdx : 0;

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _saveAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _sheetsKey,
      jsonEncode(_sheets.map((s) => s.toJson()).toList()),
    );
    await prefs.setInt(_activeSheetIdxKey, _activeSheetIndex);
    await prefs.setString(_settingsKey, jsonEncode(_settings.toJson()));
  }

  void _addHistory(HistoryEntry entry) {
    activeSheet.history.insert(0, entry);
    activeSheet.updatedAt = DateTime.now();
  }

  /// Marks the active sheet as opened right now (for Recent sorting).
  Future<void> touchActiveSheetOpened() async {
    if (_sheets.isEmpty) return;
    activeSheet.lastOpenedAt = DateTime.now();
    notifyListeners();
    await _saveAll();
  }

  // --- Multi-Sheet Management ---

  Future<void> createSheet(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final now = DateTime.now();
    _sheets.add(
      SavedLotSheet(
        id: 'sheet_${now.microsecondsSinceEpoch}',
        name: trimmed,
        categories: _buildBlankCategories(),
        createdAt: now,
        updatedAt: now,
        lastOpenedAt: now,
      ),
    );
    _activeSheetIndex = _sheets.length - 1;
    notifyListeners();
    await _saveAll();
  }

  Future<void> duplicateSheet(String sheetId) async {
    final src = _sheets.where((s) => s.id == sheetId).firstOrNull;
    if (src == null) return;
    final now = DateTime.now();
    final clonedCats = src.categories
        .map((c) => SizeCategory.fromJson(c.toJson()))
        .toList();
    _sheets.add(
      SavedLotSheet(
        id: 'sheet_${now.microsecondsSinceEpoch}',
        name: '${src.name} (Copy)',
        categories: clonedCats,
        createdAt: now,
        updatedAt: now,
        lastOpenedAt: now,
      ),
    );
    _activeSheetIndex = _sheets.length - 1;
    notifyListeners();
    await _saveAll();
  }

  Future<void> switchSheet(int index) async {
    if (index < 0 || index >= _sheets.length) return;
    _activeSheetIndex = index;
    _sheets[index].lastOpenedAt = DateTime.now();
    notifyListeners();
    await _saveAll();
  }

  Future<void> renameSheet(String sheetId, String newName) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    for (final s in _sheets) {
      if (s.id == sheetId) {
        s.name = trimmed;
        s.updatedAt = DateTime.now();
        break;
      }
    }
    notifyListeners();
    await _saveAll();
  }

  Future<void> deleteSheet(String sheetId) async {
    final idx = _sheets.indexWhere((s) => s.id == sheetId);
    if (idx == -1) return;
    _sheets.removeAt(idx);
    if (_sheets.isEmpty) {
      final now = DateTime.now();
      _sheets.add(
        SavedLotSheet(
          id: 'sheet_${now.microsecondsSinceEpoch}',
          name: 'Main Sheet',
          categories: _buildBlankCategories(),
          createdAt: now,
          updatedAt: now,
          lastOpenedAt: now,
        ),
      );
      _activeSheetIndex = 0;
    } else if (idx < _activeSheetIndex) {
      _activeSheetIndex -= 1;
    } else if (_activeSheetIndex >= _sheets.length) {
      _activeSheetIndex = _sheets.length - 1;
    }
    notifyListeners();
    await _saveAll();
  }

  // --- Category & Row Lookup ---

  SizeCategory? _findCategory(String catId) {
    for (final c in categories) {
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

  /// Lot 1 & Lot 2 (or direct edit on Lot 3/4): Direct Entry or Update
  Future<void> updateDirectLot({
    required String categoryId,
    required String rowId,
    required int lotIndex,
    required double cts,
    required double rs,
  }) async {
    if (!cts.isFinite || !rs.isFinite) return;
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
    if (!lot.amt.isFinite) lot.amt = 0.0;

    // A direct overwrite supersedes earlier incremental +/- deltas for this cell
    // so out-of-order Undo cannot subtract stale deltas from the new value.
    for (final h in activeSheet.history) {
      if (!h.isUndone &&
          h.rowId == row.id &&
          h.lotIndex == lotIndex &&
          (h.action == HistoryAction.add || h.action == HistoryAction.remove)) {
        h.isUndone = true;
      }
    }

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

  /// Lot 3: + Add
  Future<void> addToLot3({
    required String categoryId,
    required String rowId,
    required double cts,
    required double rs,
  }) async {
    if (cts <= 0.0 || !cts.isFinite || !rs.isFinite) return;
    final cat = _findCategory(categoryId);
    if (cat == null) return;
    final row = _findRow(cat, rowId);
    if (row == null) return;

    final oldCts = row.lot3.cts;
    final oldRs = row.lot3.rs;
    final oldAmt = row.lot3.amt;
    final addedAmt = cts * rs;
    if (!addedAmt.isFinite) return;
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

  /// Lot 4: - Remove
  Future<void> removeFromLot4({
    required String categoryId,
    required String rowId,
    required double cts,
    required double rs,
  }) async {
    if (cts <= 0.0 || !cts.isFinite || !rs.isFinite) return;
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

  /// Direct edit/reset for Lot 3 or Lot 4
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
    final oldRs = lot.rs;
    final oldAmt = lot.amt;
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
        action: HistoryAction.update,
        cts: cts,
        rs: rs,
        amt: lot.amt,
        oldCts: oldCts,
        oldRs: oldRs,
        oldAmt: oldAmt,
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
    final nextSr = cat.rows.isEmpty
        ? 1
        : (cat.rows.map((r) => r.srNo).reduce((a, b) => a > b ? a : b) + 1);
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
        categoryId: cat.id,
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
    final snapshot = removed.toJson();
    for (int i = 0; i < cat.rows.length; i++) {
      cat.rows[i].srNo = i + 1;
    }

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: cat.id,
        categoryName: cat.name,
        rowId: removed.id,
        rowSrNo: removed.srNo,
        lotLabel: 'Row',
        action: HistoryAction.rowDelete,
        cts: removed.totalCts,
        amt: removed.totalAmt,
        deletedRowJson: snapshot,
        deletedRowIndex: idx,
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
    categories.add(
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
        categoryId: id,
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
    final oldName = cat.name;
    cat.name = trimmed;
    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: cat.id,
        categoryName: trimmed,
        lotLabel: 'Category',
        action: HistoryAction.update,
        note: 'Renamed table "$oldName" → "$trimmed"',
      ),
    );
    notifyListeners();
    await _saveAll();
  }

  Future<void> deleteCategory(String categoryId) async {
    if (categories.length <= 1) return;
    final idx = categories.indexWhere((c) => c.id == categoryId);
    if (idx == -1) return;
    final removed = categories.removeAt(idx);
    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryId: removed.id,
        categoryName: removed.name,
        lotLabel: 'Category',
        action: HistoryAction.categoryDelete,
        cts: removed.totalCts,
        amt: removed.totalAmt,
        deletedCategoryJson: removed.toJson(),
        deletedCategoryIndex: idx,
        note: 'Deleted size category "${removed.name}"',
      ),
    );
    notifyListeners();
    await _saveAll();
  }

  Future<void> updateSettings(AppSettings newSettings) async {
    _settings = newSettings;
    notifyListeners();
    await _saveAll();
  }

  Future<void> clearHistory() async {
    activeSheet.history.clear();
    notifyListeners();
    await _saveAll();
  }

  Future<bool> undoHistoryEntry(HistoryEntry entry) async {
    if (!entry.canUndo) return false;

    if (entry.action == HistoryAction.importExcel &&
        entry.replacedCategoriesJson != null) {
      activeSheet.categories = entry.replacedCategoriesJson!
          .map((e) => SizeCategory.fromJson(e as Map<String, dynamic>))
          .toList();
      entry.isUndone = true;
      _addHistory(
        HistoryEntry(
          id: _uid(),
          timestamp: DateTime.now(),
          categoryName: 'All',
          lotLabel: 'Excel Import',
          action: HistoryAction.undo,
          cts: grandTotalCts,
          amt: grandTotalAmt,
          note: 'Restored previous sheet before import',
        ),
      );
      notifyListeners();
      await _saveAll();
      return true;
    }

    if (entry.action == HistoryAction.categoryDelete &&
        entry.deletedCategoryJson != null) {
      final restoredCat = SizeCategory.fromJson(entry.deletedCategoryJson!);
      final insertIdx =
          (entry.deletedCategoryIndex ?? categories.length)
              .clamp(0, categories.length);
      categories.insert(insertIdx, restoredCat);
      entry.isUndone = true;
      _addHistory(
        HistoryEntry(
          id: _uid(),
          timestamp: DateTime.now(),
          categoryId: restoredCat.id,
          categoryName: restoredCat.name,
          lotLabel: 'Category',
          action: HistoryAction.undo,
          cts: restoredCat.totalCts,
          amt: restoredCat.totalAmt,
          note: 'Restored deleted size "${restoredCat.name}"',
        ),
      );
      notifyListeners();
      await _saveAll();
      return true;
    }

    final cat = _findCategory(entry.categoryId);
    if (cat == null) return false;

    if (entry.action == HistoryAction.rowDelete &&
        entry.deletedRowJson != null) {
      final restored = SheetRowData.fromJson(entry.deletedRowJson!);
      final insertIdx =
          (entry.deletedRowIndex ?? cat.rows.length).clamp(0, cat.rows.length);
      cat.rows.insert(insertIdx, restored);
      for (int i = 0; i < cat.rows.length; i++) {
        cat.rows[i].srNo = i + 1;
      }
      entry.isUndone = true;
      _addHistory(
        HistoryEntry(
          id: _uid(),
          timestamp: DateTime.now(),
          categoryId: cat.id,
          categoryName: cat.name,
          rowSrNo: restored.srNo,
          lotLabel: 'Row',
          action: HistoryAction.undo,
          cts: restored.totalCts,
          amt: restored.totalAmt,
          note: 'Restored deleted Row #${restored.srNo}',
        ),
      );
      notifyListeners();
      await _saveAll();
      return true;
    }

    if (entry.rowId == null || entry.lotIndex == null) return false;
    final row = _findRow(cat, entry.rowId!);
    if (row == null) return false;

    final lot = row.getLot(entry.lotIndex!);
    if (entry.action == HistoryAction.add ||
        entry.action == HistoryAction.remove) {
      lot.cts -= entry.cts;
      lot.amt -= entry.amt;
      if (lot.cts.abs() < 1e-9) lot.cts = 0.0;
      if (lot.amt.abs() < 1e-9) lot.amt = 0.0;
      lot.rs = lot.effectiveRs;
    } else if (entry.oldCts != null &&
        entry.oldRs != null &&
        entry.oldAmt != null) {
      lot.cts = entry.oldCts!;
      lot.rs = entry.oldRs!;
      lot.amt = entry.oldAmt!;
      // Mark any newer incremental deltas for this cell as undone so they
      // cannot subtract stale deltas after reverting to an older snapshot.
      for (final h in activeSheet.history) {
        if (h.id != entry.id &&
            !h.isUndone &&
            h.rowId == entry.rowId &&
            h.lotIndex == entry.lotIndex) {
          h.isUndone = true;
        }
      }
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
    String fileName, {
    bool asNewSheet = true,
  }) async {
    if (imported.isEmpty) return;
    final cleanName = fileName.replaceAll(RegExp(r'\.xlsx$', caseSensitive: false), '');
    List<dynamic>? prevSnapshot;
    if (asNewSheet) {
      _sheets.add(
        SavedLotSheet(
          id: 'sheet_${DateTime.now().microsecondsSinceEpoch}',
          name: cleanName.isEmpty ? 'Imported Sheet' : cleanName,
          categories: imported,
        ),
      );
      _activeSheetIndex = _sheets.length - 1;
    } else {
      prevSnapshot =
          activeSheet.categories.map((c) => c.toJson()).toList();
      activeSheet.categories = imported;
    }

    _addHistory(
      HistoryEntry(
        id: _uid(),
        timestamp: DateTime.now(),
        categoryName: 'All',
        lotLabel: 'Excel Import',
        action: HistoryAction.importExcel,
        cts: grandTotalCts,
        amt: grandTotalAmt,
        replacedCategoriesJson: prevSnapshot,
        note: 'Imported "$fileName" (${imported.length} sizes)',
      ),
    );
    notifyListeners();
    await _saveAll();
  }

  Future<void> resetToBlank() async {
    activeSheet.categories = _buildBlankCategories();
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
}
