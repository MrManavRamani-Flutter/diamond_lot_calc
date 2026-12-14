import 'package:material_ui/material_ui.dart';

class SubLotData {
  double cts;
  double rs;
  double amt;

  SubLotData({
    this.cts = 0.0,
    this.rs = 0.0,
    this.amt = 0.0,
  });

  /// Effective weighted average rate when amt is accumulated across multiple entries.
  double get effectiveRs => cts == 0.0 ? 0.0 : (amt / cts);

  Map<String, dynamic> toJson() => {
        'cts': cts,
        'rs': rs,
        'amt': amt,
      };

  factory SubLotData.fromJson(Map<String, dynamic> json) {
    final cts = (json['cts'] as num?)?.toDouble() ?? 0.0;
    final rs = (json['rs'] as num?)?.toDouble() ?? 0.0;
    final amt = (json['amt'] as num?)?.toDouble() ?? (cts * rs);
    return SubLotData(cts: cts, rs: rs, amt: amt);
  }

  SubLotData copy() => SubLotData(cts: cts, rs: rs, amt: amt);
}

class SheetRowData {
  final String id;
  int srNo;
  SubLotData lot1;
  SubLotData lot2;
  SubLotData lot3; // + Add lot
  SubLotData lot4; // - Remove lot (stored as negative cts/amt when deducted)

  SheetRowData({
    required this.id,
    required this.srNo,
    SubLotData? lot1,
    SubLotData? lot2,
    SubLotData? lot3,
    SubLotData? lot4,
  })  : lot1 = lot1 ?? SubLotData(),
        lot2 = lot2 ?? SubLotData(),
        lot3 = lot3 ?? SubLotData(),
        lot4 = lot4 ?? SubLotData();

  double get totalCts => lot1.cts + lot2.cts + lot3.cts + lot4.cts;
  double get totalAmt => lot1.amt + lot2.amt + lot3.amt + lot4.amt;
  double get avgRs => totalCts == 0.0 ? 0.0 : (totalAmt / totalCts);

  SubLotData getLot(int index) {
    switch (index) {
      case 1:
        return lot1;
      case 2:
        return lot2;
      case 3:
        return lot3;
      case 4:
        return lot4;
      default:
        throw RangeError.value(index, 'lotIndex', 'Must be 1..4');
    }
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'srNo': srNo,
        'lot1': lot1.toJson(),
        'lot2': lot2.toJson(),
        'lot3': lot3.toJson(),
        'lot4': lot4.toJson(),
      };

  factory SheetRowData.fromJson(Map<String, dynamic> json) => SheetRowData(
        id: json['id'] as String,
        srNo: json['srNo'] as int,
        lot1: SubLotData.fromJson(json['lot1'] as Map<String, dynamic>),
        lot2: SubLotData.fromJson(json['lot2'] as Map<String, dynamic>),
        lot3: SubLotData.fromJson(json['lot3'] as Map<String, dynamic>),
        lot4: SubLotData.fromJson(json['lot4'] as Map<String, dynamic>),
      );
}

class SizeCategory {
  final String id;
  String name;
  List<SheetRowData> rows;

  SizeCategory({
    required this.id,
    required this.name,
    required this.rows,
  });

  double sumLotCts(int lotIndex) =>
      rows.fold(0.0, (sum, r) => sum + r.getLot(lotIndex).cts);

  double sumLotAmt(int lotIndex) =>
      rows.fold(0.0, (sum, r) => sum + r.getLot(lotIndex).amt);

  double avgLotRs(int lotIndex) {
    final c = sumLotCts(lotIndex);
    final a = sumLotAmt(lotIndex);
    return c == 0.0 ? 0.0 : (a / c);
  }

  double get totalCts => rows.fold(0.0, (sum, r) => sum + r.totalCts);
  double get totalAmt => rows.fold(0.0, (sum, r) => sum + r.totalAmt);
  double get avgRs => totalCts == 0.0 ? 0.0 : (totalAmt / totalCts);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'rows': rows.map((r) => r.toJson()).toList(),
      };

  factory SizeCategory.fromJson(Map<String, dynamic> json) => SizeCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        rows: (json['rows'] as List<dynamic>)
            .map((e) => SheetRowData.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

enum HistoryAction {
  entry,
  update,
  add,
  remove,
  rowAdd,
  rowDelete,
  categoryAdd,
  categoryDelete,
  categoryRename,
  undo,
}

class HistoryEntry {
  final String id;
  final DateTime timestamp;
  final String categoryId;
  final String categoryName;
  final String? rowId;
  final int? rowSrNo;
  final int? lotIndex;
  final String lotLabel;
  final HistoryAction action;
  final double cts;
  final double rs;
  final double amt;
  final double? oldCts;
  final double? oldRs;
  final double? oldAmt;
  final Map<String, dynamic>? deletedRowJson;
  final int? deletedRowIndex;
  final Map<String, dynamic>? deletedCategoryJson;
  final int? deletedCategoryIndex;
  bool isUndone;
  final String note;

  HistoryEntry({
    required this.id,
    required this.timestamp,
    this.categoryId = '',
    required this.categoryName,
    this.rowId,
    this.rowSrNo,
    this.lotIndex,
    required this.lotLabel,
    required this.action,
    this.cts = 0.0,
    this.rs = 0.0,
    this.amt = 0.0,
    this.oldCts,
    this.oldRs,
    this.oldAmt,
    this.deletedRowJson,
    this.deletedRowIndex,
    this.deletedCategoryJson,
    this.deletedCategoryIndex,
    this.isUndone = false,
    this.note = '',
  });

  bool get canUndo =>
      !isUndone &&
      ((rowId != null &&
              lotIndex != null &&
              (action == HistoryAction.entry ||
                  action == HistoryAction.update ||
                  action == HistoryAction.add ||
                  action == HistoryAction.remove)) ||
          (action == HistoryAction.rowDelete && deletedRowJson != null) ||
          (action == HistoryAction.categoryDelete &&
              deletedCategoryJson != null));

  Map<String, dynamic> toJson() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'categoryId': categoryId,
        'categoryName': categoryName,
        'rowId': rowId,
        'rowSrNo': rowSrNo,
        'lotIndex': lotIndex,
        'lotLabel': lotLabel,
        'action': action.name,
        'cts': cts,
        'rs': rs,
        'amt': amt,
        'oldCts': oldCts,
        'oldRs': oldRs,
        'oldAmt': oldAmt,
        'deletedRowJson': deletedRowJson,
        'deletedRowIndex': deletedRowIndex,
        'deletedCategoryJson': deletedCategoryJson,
        'deletedCategoryIndex': deletedCategoryIndex,
        'isUndone': isUndone,
        'note': note,
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> json) => HistoryEntry(
        id: json['id'] as String,
        timestamp: DateTime.parse(json['timestamp'] as String),
        categoryId: (json['categoryId'] as String?) ?? '',
        categoryName: json['categoryName'] as String,
        rowId: json['rowId'] as String?,
        rowSrNo: json['rowSrNo'] as int?,
        lotIndex: json['lotIndex'] as int?,
        lotLabel: json['lotLabel'] as String,
        action: HistoryAction.values.firstWhere(
          (e) => e.name == json['action'],
          orElse: () => HistoryAction.entry,
        ),
        cts: (json['cts'] as num?)?.toDouble() ?? 0.0,
        rs: (json['rs'] as num?)?.toDouble() ?? 0.0,
        amt: (json['amt'] as num?)?.toDouble() ?? 0.0,
        oldCts: (json['oldCts'] as num?)?.toDouble(),
        oldRs: (json['oldRs'] as num?)?.toDouble(),
        oldAmt: (json['oldAmt'] as num?)?.toDouble(),
        deletedRowJson: json['deletedRowJson'] as Map<String, dynamic>?,
        deletedRowIndex: json['deletedRowIndex'] as int?,
        deletedCategoryJson:
            json['deletedCategoryJson'] as Map<String, dynamic>?,
        deletedCategoryIndex: json['deletedCategoryIndex'] as int?,
        isUndone: (json['isUndone'] as bool?) ?? false,
        note: (json['note'] as String?) ?? '',
      );
}

class SavedLotSheet {
  final String id;
  String name;
  List<SizeCategory> categories;
  List<HistoryEntry> history;
  DateTime createdAt;
  DateTime updatedAt;
  DateTime lastOpenedAt;
  bool isPinned;

  SavedLotSheet({
    required this.id,
    required this.name,
    required this.categories,
    List<HistoryEntry>? history,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? lastOpenedAt,
    this.isPinned = false,
  })  : history = history ?? [],
        createdAt = createdAt ?? DateTime.now(),
        updatedAt = updatedAt ?? DateTime.now(),
        lastOpenedAt = lastOpenedAt ?? DateTime.now();

  double get totalCts => categories.fold(0.0, (sum, c) => sum + c.totalCts);
  double get totalAmt => categories.fold(0.0, (sum, c) => sum + c.totalAmt);
  int get entryCount {
    int count = 0;
    for (final c in categories) {
      for (final r in c.rows) {
        for (int li = 1; li <= 4; li++) {
          final l = r.getLot(li);
          if (l.cts.abs() > 1e-9 || l.rs.abs() > 1e-9 || l.amt.abs() > 1e-9) {
            count++;
          }
        }
      }
    }
    return count;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'categories': categories.map((c) => c.toJson()).toList(),
        'history': history.map((h) => h.toJson()).toList(),
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'lastOpenedAt': lastOpenedAt.toIso8601String(),
        'isPinned': isPinned,
      };

  factory SavedLotSheet.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    return SavedLotSheet(
      id: json['id'] as String,
      name: json['name'] as String,
      categories: (json['categories'] as List<dynamic>)
          .map((e) => SizeCategory.fromJson(e as Map<String, dynamic>))
          .toList(),
      history: (json['history'] as List<dynamic>?)
              ?.map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'] as String) ?? now)
          : now,
      updatedAt: json['updatedAt'] != null
          ? (DateTime.tryParse(json['updatedAt'] as String) ?? now)
          : now,
      lastOpenedAt: json['lastOpenedAt'] != null
          ? (DateTime.tryParse(json['lastOpenedAt'] as String) ?? now)
          : now,
      isPinned: (json['isPinned'] as bool?) ?? false,
    );
  }
}

enum BinItemType { row, category, sheet }

class BinItem {
  final String id;
  final BinItemType type;
  final DateTime deletedAt;
  final String sheetId;
  final String sheetName;
  final String? categoryId;
  final String? categoryName;
  final int originalIndex;
  final Map<String, dynamic> dataJson;
  final String summary;

  BinItem({
    required this.id,
    required this.type,
    required this.deletedAt,
    required this.sheetId,
    required this.sheetName,
    this.categoryId,
    this.categoryName,
    required this.originalIndex,
    required this.dataJson,
    this.summary = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'deletedAt': deletedAt.toIso8601String(),
        'sheetId': sheetId,
        'sheetName': sheetName,
        'categoryId': categoryId,
        'categoryName': categoryName,
        'originalIndex': originalIndex,
        'dataJson': dataJson,
        'summary': summary,
      };

  factory BinItem.fromJson(Map<String, dynamic> json) => BinItem(
        id: json['id'] as String,
        type: BinItemType.values.firstWhere(
          (e) => e.name == json['type'],
          orElse: () => BinItemType.row,
        ),
        deletedAt: DateTime.tryParse(json['deletedAt'] as String? ?? '') ??
            DateTime.now(),
        sheetId: (json['sheetId'] as String?) ?? '',
        sheetName: (json['sheetName'] as String?) ?? '',
        categoryId: json['categoryId'] as String?,
        categoryName: json['categoryName'] as String?,
        originalIndex: (json['originalIndex'] as int?) ?? 0,
        dataJson: Map<String, dynamic>.from(
            json['dataJson'] as Map<dynamic, dynamic>),
        summary: (json['summary'] as String?) ?? '',
      );
}

enum AppThemePreset {
  excelGreen('Excel Green', Color(0xFF1D6F42)),
  classicBlue('Classic Blue', Color(0xFF1565C0)),
  royalIndigo('Royal Indigo', Color(0xFF3949AB)),
  warmAmber('Warm Amber', Color(0xFFD97706)),
  tealSlate('Teal Slate', Color(0xFF0F766E));

  final String label;
  final Color seedColor;
  const AppThemePreset(this.label, this.seedColor);
}

class AppSettings {
  int ctsDecimals; // 2 or 3
  int rateDecimals; // 0 or 2
  double fontSize; // 12.0 to 20.0
  AppThemePreset themePreset;
  bool isDarkMode;
  String lot1Name;
  String lot2Name;
  String lot3Name;
  String lot4Name;

  AppSettings({
    this.ctsDecimals = 2,
    this.rateDecimals = 0,
    this.fontSize = 14.0,
    this.themePreset = AppThemePreset.excelGreen,
    this.isDarkMode = false,
    this.lot1Name = 'Lot 1 (Entry)',
    this.lot2Name = 'Lot 2 (Entry)',
    this.lot3Name = 'Lot 3 (+ Add)',
    this.lot4Name = 'Lot 4 (- Remove)',
  });

  String get currencySymbol => '₹';

  String getLotName(int index) {
    switch (index) {
      case 1:
        return lot1Name;
      case 2:
        return lot2Name;
      case 3:
        return lot3Name;
      case 4:
        return lot4Name;
      default:
        return 'Lot $index';
    }
  }

  Map<String, dynamic> toJson() => {
        'ctsDecimals': ctsDecimals,
        'rateDecimals': rateDecimals,
        'fontSize': fontSize,
        'themePreset': themePreset.name,
        'isDarkMode': isDarkMode,
        'lot1Name': lot1Name,
        'lot2Name': lot2Name,
        'lot3Name': lot3Name,
        'lot4Name': lot4Name,
      };

  factory AppSettings.fromJson(Map<String, dynamic> json) => AppSettings(
        ctsDecimals: (json['ctsDecimals'] as int?) ?? 2,
        rateDecimals: (json['rateDecimals'] as int?) ?? 0,
        fontSize: ((json['fontSize'] as num?)?.toDouble() ?? 14.0).clamp(12.0, 20.0),
        themePreset: AppThemePreset.values.firstWhere(
          (e) => e.name == json['themePreset'],
          orElse: () => AppThemePreset.excelGreen,
        ),
        isDarkMode: (json['isDarkMode'] as bool?) ?? false,
        lot1Name: (json['lot1Name'] as String?) ?? 'Lot 1 (Entry)',
        lot2Name: (json['lot2Name'] as String?) ?? 'Lot 2 (Entry)',
        lot3Name: (json['lot3Name'] as String?) ?? 'Lot 3 (+ Add)',
        lot4Name: (json['lot4Name'] as String?) ?? 'Lot 4 (- Remove)',
      );
}

