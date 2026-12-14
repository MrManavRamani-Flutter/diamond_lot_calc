import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';
import '../widgets/action_lot_cell.dart';
import '../widgets/edit_lot_dialog.dart';
import '../widgets/lot_action_dialog.dart';
import '../widgets/text_prompt_dialog.dart';

class _LotColumnMetrics {
  final double ctsW;
  final double rsW;
  final double amtW;
  final double totalW;

  const _LotColumnMetrics({
    required this.ctsW,
    required this.rsW,
    required this.amtW,
    required this.totalW,
  });
}

class _SummaryColumnMetrics {
  final double ctsW;
  final double avgW;
  final double amtW;
  final double pctW;
  final double totalW;

  const _SummaryColumnMetrics({
    required this.ctsW,
    required this.avgW,
    required this.amtW,
    required this.pctW,
    required this.totalW,
  });
}

class SpreadsheetScreen extends StatefulWidget {
  final AppState appState;
  const SpreadsheetScreen({super.key, required this.appState});

  @override
  State<SpreadsheetScreen> createState() => _SpreadsheetScreenState();
}

class _SpreadsheetScreenState extends State<SpreadsheetScreen> {
  double _zoomScale = 0.85;
  bool _hideEmptyRows = false;
  final ScrollController _verticalCtrl = ScrollController();
  final Map<String, GlobalKey> _categoryKeys = {};
  final Map<String, ScrollController> _hScrollCtrls = {};
  bool _isSyncingScroll = false;

  ScrollController _hCtrlFor(String catId) {
    return _hScrollCtrls.putIfAbsent(catId, () {
      final ctrl = ScrollController();
      ctrl.addListener(() => _syncHorizontal(catId));
      return ctrl;
    });
  }

  void _syncHorizontal(String sourceId) {
    if (_isSyncingScroll) return;
    final src = _hScrollCtrls[sourceId];
    if (src == null || !src.hasClients) return;
    _isSyncingScroll = true;
    final offset = src.offset;
    for (final entry in _hScrollCtrls.entries) {
      if (entry.key == sourceId) continue;
      final other = entry.value;
      if (other.hasClients) {
        final target = offset.clamp(0.0, other.position.maxScrollExtent);
        if ((other.offset - target).abs() > 0.5) {
          other.jumpTo(target);
        }
      }
    }
    _isSyncingScroll = false;
  }

  GlobalKey _keyForCategory(String catId) =>
      _categoryKeys.putIfAbsent(catId, () => GlobalKey());

  Future<void> _jumpToCategory(String catId) async {
    final key = _categoryKeys[catId];
    final ctx = key?.currentContext;
    if (ctx != null) {
      await Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
        alignment: 0.05,
      );
    }
  }

  void _pruneStaleControllers(List<SizeCategory> categories) {
    final activeIds = categories.map((c) => c.id).toSet();
    final staleScrollIds = _hScrollCtrls.keys.where((id) {
      final baseId =
          id.endsWith('_hdr') ? id.substring(0, id.length - 4) : id;
      return !activeIds.contains(baseId);
    }).toList();
    for (final id in staleScrollIds) {
      _hScrollCtrls.remove(id)?.dispose();
    }
    _categoryKeys.removeWhere((id, _) => !activeIds.contains(id));
  }

  @override
  void dispose() {
    _verticalCtrl.dispose();
    for (final c in _hScrollCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _measureText(String text, TextStyle style, TextScaler textScaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    return painter.width;
  }

  /// Dynamically measures widest Cts, Rate, and Amt strings by pixel width so no cell ever clips/ellipsizes.
  ({
    _LotColumnMetrics lot1,
    _LotColumnMetrics lot2,
    _LotColumnMetrics lot3,
    _LotColumnMetrics lot4,
    _SummaryColumnMetrics summary,
  }) _computeColumnMetrics(
    List<SizeCategory> categories,
    AppSettings settings,
    double fs,
    TextScaler textScaler,
  ) {
    final gap = 6.0 * _zoomScale;
    final hPad = (14.0 * _zoomScale) + 2.0;
    final valStyle = TextStyle(
      fontSize: fs - (1 * _zoomScale),
      fontWeight: FontWeight.w700,
    );
    final rateStyle = TextStyle(
      fontSize: fs - (1 * _zoomScale),
      fontWeight: FontWeight.w600,
    );

    _LotColumnMetrics measureLot(int lotIdx, {double extraBtnW = 0.0}) {
      double ctsW = math.max(
          52.0 * _zoomScale, _measureText('000.00', valStyle, textScaler) + 8);
      double rsW = math.max(
          58.0 * _zoomScale, _measureText('₹00,000', rateStyle, textScaler) + 8);
      double amtW = math.max(
          76.0 * _zoomScale, _measureText('₹0,00,000', valStyle, textScaler) + 10);

      for (final cat in categories) {
        final tc = AppFormatters.formatCts(cat.sumLotCts(lotIdx), settings);
        ctsW = math.max(ctsW, _measureText(tc, valStyle, textScaler) + 8);
        final ar =
            'Avg: ${AppFormatters.formatRate(cat.avgLotRs(lotIdx), settings)}';
        rsW = math.max(rsW, _measureText(ar, rateStyle, textScaler) + 8);
        final ta = AppFormatters.formatAmt(cat.sumLotAmt(lotIdx), settings);
        amtW = math.max(amtW, _measureText(ta, valStyle, textScaler) + 10);

        for (final row in cat.rows) {
          final l = row.getLot(lotIdx);
          if (l.cts.abs() > 1e-9 || l.rs.abs() > 1e-9 || l.amt.abs() > 1e-9) {
            final rc = AppFormatters.formatCts(l.cts, settings);
            ctsW = math.max(ctsW, _measureText(rc, valStyle, textScaler) + 8);
            final rr = AppFormatters.formatRate(
              lotIdx <= 2 ? l.rs : l.effectiveRs,
              settings,
            );
            rsW = math.max(rsW, _measureText(rr, rateStyle, textScaler) + 8);
            final ra = AppFormatters.formatAmt(l.amt, settings);
            amtW = math.max(amtW, _measureText(ra, valStyle, textScaler) + 10);
          }
        }
      }

      final totalW = ctsW + rsW + amtW + (gap * 2) + hPad + extraBtnW;

      return _LotColumnMetrics(
        ctsW: ctsW,
        rsW: rsW,
        amtW: amtW,
        totalW: totalW,
      );
    }

    // Measure Row Summary block by pixel width
    double sCtsW = math.max(
        56.0 * _zoomScale, _measureText('000.00', valStyle, textScaler) + 8);
    double sAvgW = math.max(
        66.0 * _zoomScale, _measureText('₹00,000', valStyle, textScaler) + 8);
    double sAmtW = math.max(
        88.0 * _zoomScale, _measureText('₹0,00,000', valStyle, textScaler) + 10);

    for (final cat in categories) {
      final cc = AppFormatters.formatCts(cat.totalCts, settings);
      sCtsW = math.max(sCtsW, _measureText(cc, valStyle, textScaler) + 8);
      final ca = AppFormatters.formatRate(cat.avgRs, settings);
      sAvgW = math.max(sAvgW, _measureText(ca, valStyle, textScaler) + 8);
      final cm = AppFormatters.formatAmt(cat.totalAmt, settings);
      sAmtW = math.max(sAmtW, _measureText(cm, valStyle, textScaler) + 10);
      for (final row in cat.rows) {
        final rc = AppFormatters.formatCts(row.totalCts, settings);
        sCtsW = math.max(sCtsW, _measureText(rc, valStyle, textScaler) + 8);
        final ra = AppFormatters.formatRate(row.avgRs, settings);
        sAvgW = math.max(sAvgW, _measureText(ra, valStyle, textScaler) + 8);
        final rm = AppFormatters.formatAmt(row.totalAmt, settings);
        sAmtW = math.max(sAmtW, _measureText(rm, valStyle, textScaler) + 10);
      }
    }

    final sPctW = math.max(
        54.0 * _zoomScale, _measureText('100.00%', rateStyle, textScaler) + 10);
    final sTotalW =
        sCtsW + sAvgW + sAmtW + sPctW + (gap * 3) + (18.0 * _zoomScale) + 2.0;

    final btnStyle = TextStyle(
      fontSize: 11 * _zoomScale,
      fontWeight: FontWeight.bold,
    );
    final addBtnW = math.max(
      86.0 * _zoomScale,
      _measureText('Add', btnStyle, textScaler) + (36.0 * _zoomScale),
    );
    final removeBtnW = math.max(
      106.0 * _zoomScale,
      _measureText('Remove', btnStyle, textScaler) + (36.0 * _zoomScale),
    );

    return (
      lot1: measureLot(1),
      lot2: measureLot(2),
      lot3: measureLot(3, extraBtnW: addBtnW),
      lot4: measureLot(4, extraBtnW: removeBtnW),
      summary: _SummaryColumnMetrics(
        ctsW: sCtsW,
        avgW: sAvgW,
        amtW: sAmtW,
        pctW: sPctW,
        totalW: sTotalW,
      ),
    );
  }

  void _showUndoSnackBar(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(milliseconds: 1500),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () {
            final target =
                widget.appState.history.where((h) => h.canUndo).firstOrNull;
            if (target != null) {
              widget.appState.undoHistoryEntry(target);
            }
          },
        ),
      ),
    );
  }

  bool _isRowNonEmpty(SheetRowData r) =>
      r.lot1.cts.abs() > 1e-9 ||
      r.lot1.amt.abs() > 1e-9 ||
      r.lot2.cts.abs() > 1e-9 ||
      r.lot2.amt.abs() > 1e-9 ||
      r.lot3.cts.abs() > 1e-9 ||
      r.lot3.amt.abs() > 1e-9 ||
      r.lot4.cts.abs() > 1e-9 ||
      r.lot4.amt.abs() > 1e-9;

  Future<void> _editDirectLot(
    SizeCategory cat,
    SheetRowData initialRow,
    int lotIndex,
  ) async {
    var rowIdx = cat.rows.indexWhere((r) => r.id == initialRow.id);
    if (rowIdx == -1) return;

    while (mounted) {
      final row = cat.rows[rowIdx];
      if (!mounted) break;
      final res = await showDialog<Map<String, double>>(
        context: context,
        builder: (_) => EditLotDialog(
          categoryName: cat.name,
          rowSrNo: row.srNo,
          lotName: widget.appState.settings.getLotName(lotIndex),
          initialData: row.getLot(lotIndex),
          settings: widget.appState.settings,
          allowNegativeCts: lotIndex == 4,
        ),
      );
      if (res == null) break;

      final unchanged = res['unchanged'] == 1.0;
      if (!unchanged) {
        final cts = res['cts'] ?? 0.0;
        final rs = res['rs'] ?? 0.0;
        if (lotIndex <= 2) {
          await widget.appState.updateDirectLot(
            categoryId: cat.id,
            rowId: row.id,
            lotIndex: lotIndex,
            cts: cts,
            rs: rs,
          );
        } else {
          await widget.appState.updateAccumulatedLotDirect(
            categoryId: cat.id,
            rowId: row.id,
            lotIndex: lotIndex,
            cts: cts,
            rs: rs,
          );
        }
        _showUndoSnackBar('Updated ${cat.name} • Row #${row.srNo}');
      }

      if (res['next'] == 1.0) {
        if (_hideEmptyRows) {
          var nextIdx = rowIdx + 1;
          while (
              nextIdx < cat.rows.length && !_isRowNonEmpty(cat.rows[nextIdx])) {
            nextIdx++;
          }
          if (nextIdx >= cat.rows.length) break;
          rowIdx = nextIdx;
        } else {
          if (rowIdx + 1 >= cat.rows.length) {
            await widget.appState.addRow(cat.id);
            if (!mounted) break;
          }
          rowIdx += 1;
          if (rowIdx >= cat.rows.length) break;
        }
      } else {
        break;
      }
    }
  }

  Future<void> _openActionLotDialog(
    SizeCategory cat,
    SheetRowData row,
    bool isRemove,
  ) async {
    final beforeCount = widget.appState.history.length;
    await showDialog<void>(
      context: context,
      builder: (_) => LotActionDialog(
        categoryName: cat.name,
        rowSrNo: row.srNo,
        lotName: isRemove
            ? widget.appState.settings.lot4Name
            : widget.appState.settings.lot3Name,
        currentLot: isRemove ? row.lot4 : row.lot3,
        rowTotalCts: row.totalCts,
        settings: widget.appState.settings,
        isRemove: isRemove,
        onApply: (cts, rs) {
          if (isRemove) {
            return widget.appState.removeFromLot4(
              categoryId: cat.id,
              rowId: row.id,
              cts: cts,
              rs: rs,
            );
          } else {
            return widget.appState.addToLot3(
              categoryId: cat.id,
              rowId: row.id,
              cts: cts,
              rs: rs,
            );
          }
        },
      ),
    );
    if (widget.appState.history.length > beforeCount) {
      _showUndoSnackBar(
        '${isRemove ? 'Removed from' : 'Added to'} ${cat.name} • Row #${row.srNo}',
      );
    }
  }

  Future<void> _confirmDeleteRow(SizeCategory cat, SheetRowData row) async {
    final settings = widget.appState.settings;
    final hasData = row.totalCts != 0.0 || row.totalAmt != 0.0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete Row #${row.srNo}?'),
        content: Text(
          hasData
              ? 'This will remove Row #${row.srNo} (${AppFormatters.formatCts(row.totalCts, settings)} Cts, ${AppFormatters.formatAmt(row.totalAmt, settings)}) from ${cat.name}.'
              : 'Are you sure you want to delete Row #${row.srNo} from ${cat.name}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.appState.deleteRow(cat.id, row.id);
      _showUndoSnackBar('Deleted Row #${row.srNo} from ${cat.name}');
    }
  }

  Future<void> _renameCategoryDialog(SizeCategory cat) async {
    final newName = await TextPromptDialog.show(
      context,
      title: 'Rename Size Category',
      initialValue: cat.name,
    );
    if (newName != null && newName.trim().isNotEmpty) {
      await widget.appState.renameCategory(cat.id, newName);
    }
  }

  Future<void> _confirmDeleteCategory(SizeCategory cat) async {
    if (widget.appState.categories.length <= 1) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${cat.name}"?'),
        content: const Text(
            'All rows inside this size category will be removed.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.appState.deleteCategory(cat.id);
      _showUndoSnackBar('Deleted table "${cat.name}"');
    }
  }

  Future<void> _addCategoryDialog() async {
    final name = await TextPromptDialog.show(
      context,
      title: 'Add Size Category',
      labelText: 'Size Name (e.g. +9, -11, +6.5-9)',
      confirmLabel: 'Add',
    );
    if (name != null && name.trim().isNotEmpty) {
      await widget.appState.addCategory(name);
    }
  }

  void _zoomIn() {
    setState(() {
      _zoomScale = (_zoomScale + 0.10).clamp(0.50, 1.50);
    });
  }

  void _zoomOut() {
    setState(() {
      _zoomScale = (_zoomScale - 0.10).clamp(0.50, 1.50);
    });
  }

  void _resetZoom() {
    setState(() {
      _zoomScale = 1.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final settings = state.settings;
    final theme = Theme.of(context);
    _pruneStaleControllers(state.categories);

    final fs = settings.fontSize * _zoomScale;
    final srW = 44.0 * _zoomScale;
    final delW = 42.0 * _zoomScale;

    final metrics = _computeColumnMetrics(
      state.categories,
      settings,
      fs,
      MediaQuery.textScalerOf(context),
    );
    final totalGridW = srW +
        metrics.lot1.totalW +
        metrics.lot2.totalW +
        metrics.lot3.totalW +
        metrics.lot4.totalW +
        metrics.summary.totalW +
        delW;

    final stickyHeaderH = 48.0 + (30.0 * _zoomScale) + (26.0 * _zoomScale);

    return Scrollbar(
      controller: _verticalCtrl,
      thumbVisibility: true,
      child: CustomScrollView(
        controller: _verticalCtrl,
        slivers: [
          // 1. Grand Summary Table
          SliverToBoxAdapter(
            child: _buildGrandSummaryCard(state, settings, theme),
          ),

          // 2. Zoom Controls & Add Size Toolbar
          SliverToBoxAdapter(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.zoom_in,
                          size: 18, color: theme.colorScheme.primary),
                      const SizedBox(width: 4),
                      IconButton(
                        icon: const Icon(Icons.remove_circle_outline, size: 20),
                        tooltip: 'Zoom Out',
                        visualDensity: VisualDensity.compact,
                        onPressed: _zoomScale <= 0.50 ? null : _zoomOut,
                      ),
                      InkWell(
                        onTap: _resetZoom,
                        borderRadius: BorderRadius.circular(6),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 4),
                          child: Text(
                            '${(_zoomScale * 100).round()}%',
                            style: TextStyle(
                              fontSize: settings.fontSize - 1,
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle_outline, size: 20),
                        tooltip: 'Zoom In',
                        visualDensity: VisualDensity.compact,
                        onPressed: _zoomScale >= 1.50 ? null : _zoomIn,
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        onPressed: _addCategoryDialog,
                        icon: const Icon(Icons.add, size: 16),
                        label: const Text('Add Size'),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          visualDensity: VisualDensity.compact,
                          avatar: Icon(
                            _hideEmptyRows
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                            size: 15,
                          ),
                          label: Text(
                            'Hide Empty',
                            style: TextStyle(fontSize: settings.fontSize - 2),
                          ),
                          selected: _hideEmptyRows,
                          onSelected: (v) => setState(() => _hideEmptyRows = v),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Jump: ',
                          style: TextStyle(
                            fontSize: settings.fontSize - 2,
                            color: theme.hintColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        ...state.categories.map((c) => Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  c.name,
                                  style: TextStyle(
                                    fontSize: settings.fontSize - 2,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                onPressed: () => _jumpToCategory(c.id),
                              ),
                            )),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. ALL Size Categories with Sticky Pinned Headers
          for (int catIdx = 0; catIdx < state.categories.length; catIdx++) ...[
            const SliverToBoxAdapter(child: SizedBox(height: 12)),
            SliverMainAxisGroup(
              slivers: [
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _StickyCategoryHeaderDelegate(
                    height: stickyHeaderH,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(10)),
                        border: Border(
                          top: BorderSide(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                          left: BorderSide(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                          right: BorderSide(
                            color: theme.colorScheme.primary
                                .withValues(alpha: 0.45),
                            width: 1.2,
                          ),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 46,
                            child: _buildCategoryControlBar(
                              state.categories[catIdx],
                              catIdx,
                              state.categories.length,
                              settings,
                              theme,
                            ),
                          ),
                          SingleChildScrollView(
                            controller:
                                _hCtrlFor('${state.categories[catIdx].id}_hdr'),
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: totalGridW,
                              child: Column(
                                children: [
                                  _buildGroupHeaderRow(
                                    state.categories[catIdx],
                                    settings,
                                    theme,
                                    fs,
                                    srW,
                                    metrics.lot1.totalW,
                                    metrics.lot2.totalW,
                                    metrics.lot3.totalW,
                                    metrics.lot4.totalW,
                                    metrics.summary.totalW,
                                    delW,
                                  ),
                                  _buildSubHeaderRow(
                                    settings,
                                    theme,
                                    fs,
                                    srW,
                                    metrics.lot1,
                                    metrics.lot2,
                                    metrics.lot3,
                                    metrics.lot4,
                                    metrics.summary,
                                    delW,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Container(
                    key: _keyForCategory(state.categories[catIdx].id),
                    margin: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surface,
                      borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(10)),
                      border: Border(
                        bottom: BorderSide(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                        left: BorderSide(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                        right: BorderSide(
                          color:
                              theme.colorScheme.primary.withValues(alpha: 0.45),
                          width: 1.2,
                        ),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: SingleChildScrollView(
                      controller: _hCtrlFor(state.categories[catIdx].id),
                      scrollDirection: Axis.horizontal,
                      child: SizedBox(
                        width: totalGridW,
                        child: _buildCategoryBodyBlock(
                          state.categories[catIdx],
                          settings,
                          theme,
                          fs,
                          srW,
                          delW,
                          metrics.lot1,
                          metrics.lot2,
                          metrics.lot3,
                          metrics.lot4,
                          metrics.summary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 28)),
        ],
      ),
    );
  }

  Widget _buildCategoryControlBar(
    SizeCategory cat,
    int catIdx,
    int totalCats,
    AppSettings settings,
    ThemeData theme,
  ) {
    final canDelete = totalCats > 1;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
        border: Border(
          bottom: BorderSide(
            color: theme.colorScheme.primary.withValues(alpha: 0.35),
          ),
        ),
      ),
      child: Row(
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                cat.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: settings.fontSize,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${AppFormatters.formatCts(cat.totalCts, settings)} Cts',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: settings.fontSize - 2,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          if (totalCats > 1) ...[
            IconButton(
              icon: const Icon(Icons.arrow_upward, size: 17),
              tooltip: 'Move Table Up',
              visualDensity: VisualDensity.compact,
              onPressed: catIdx == 0
                  ? null
                  : () => widget.appState.moveCategory(cat.id, -1),
            ),
            IconButton(
              icon: const Icon(Icons.arrow_downward, size: 17),
              tooltip: 'Move Table Down',
              visualDensity: VisualDensity.compact,
              onPressed: catIdx >= totalCats - 1
                  ? null
                  : () => widget.appState.moveCategory(cat.id, 1),
            ),
          ],
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            tooltip: 'Rename Table',
            visualDensity: VisualDensity.compact,
            onPressed: () => _renameCategoryDialog(cat),
          ),
          if (canDelete)
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  size: 18, color: Colors.red),
              tooltip: 'Delete Extra Table',
              visualDensity: VisualDensity.compact,
              onPressed: () => _confirmDeleteCategory(cat),
            ),
          const SizedBox(width: 4),
          FilledButton.tonalIcon(
            onPressed: () => widget.appState.addRow(cat.id),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add Row'),
            style: FilledButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryBodyBlock(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    double delW,
    _LotColumnMetrics m1,
    _LotColumnMetrics m2,
    _LotColumnMetrics m3,
    _LotColumnMetrics m4,
    _SummaryColumnMetrics mSum,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (int i = 0; i < cat.rows.length; i++)
          if (!_hideEmptyRows || _isRowNonEmpty(cat.rows[i]))
            _buildDataRow(
              cat,
              cat.rows[i],
              i,
              settings,
              theme,
              fs,
              srW,
              m1,
              m2,
              m3,
              m4,
              mSum,
              delW,
            ),
        _buildTotalFooterRow(
          cat,
          settings,
          theme,
          fs,
          srW,
          m1,
          m2,
          m3,
          m4,
          mSum,
          delW,
        ),
        _buildAvgFooterRow(
          cat,
          settings,
          theme,
          fs,
          srW,
          m1,
          m2,
          m3,
          m4,
          mSum,
          delW,
        ),
      ],
    );
  }

  String _buildSummaryShareText(AppState state, AppSettings settings) {
    final grandCts = state.grandTotalCts;
    final buf = StringBuffer();
    buf.writeln('*Diamond Lot Calc — Summary*');
    buf.writeln('─────────────────────');
    for (final c in state.categories) {
      final share = grandCts == 0 ? 0.0 : (c.totalCts / grandCts);
      buf.writeln(
          '• ${c.name}: ${AppFormatters.formatCts(c.totalCts, settings)} Cts | Avg ${AppFormatters.formatRate(c.avgRs, settings)} | ${AppFormatters.formatAmt(c.totalAmt, settings)} (${AppFormatters.formatPercent(share)})');
    }
    buf.writeln('─────────────────────');
    buf.writeln(
        '*GRAND TOTAL:* ${AppFormatters.formatCts(grandCts, settings)} Cts | Avg ${AppFormatters.formatRate(state.grandAvgRs, settings)} | ${AppFormatters.formatAmt(state.grandTotalAmt, settings)}');
    return buf.toString();
  }

  Widget _buildGrandSummaryCard(
    AppState state,
    AppSettings settings,
    ThemeData theme,
  ) {
    final fs = settings.fontSize;
    final grandCts = state.grandTotalCts;

    return Card(
      margin: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      elevation: 1,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.table_chart,
                    size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Grand Summary (All Sizes)',
                    style: TextStyle(
                      fontSize: fs,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.copy, size: 18),
                  tooltip: 'Copy Summary',
                  visualDensity: VisualDensity.compact,
                  onPressed: () async {
                    final text = _buildSummaryShareText(state, settings);
                    await Clipboard.setData(ClipboardData(text: text));
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Summary copied for WhatsApp!')),
                      );
                    }
                  },
                ),
                Builder(
                  builder: (btnCtx) => IconButton(
                    icon: const Icon(Icons.share, size: 18),
                    tooltip: 'Share Summary (WhatsApp)',
                    visualDensity: VisualDensity.compact,
                    onPressed: () {
                      final box = btnCtx.findRenderObject() as RenderBox?;
                      final origin = box != null
                          ? (box.localToGlobal(Offset.zero) & box.size)
                          : const Rect.fromLTWH(0, 0, 100, 100);
                      final text = _buildSummaryShareText(state, settings);
                      SharePlus.instance.share(
                        ShareParams(
                          text: text,
                          subject: 'Diamond Lot Summary',
                          sharePositionOrigin: origin,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 30,
                dataRowMinHeight: 28,
                dataRowMaxHeight: 32,
                columnSpacing: 16,
                horizontalMargin: 8,
                border: TableBorder.all(
                    color: theme.dividerColor.withValues(alpha: 0.5)),
                columns: [
                  DataColumn(
                      label: Text('Size',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('Cts',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('Avg Rate',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('Total Amt',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('%',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                ],
                rows: [
                  ...state.categories.map((c) {
                    final share = grandCts == 0 ? 0.0 : (c.totalCts / grandCts);
                    return DataRow(cells: [
                      DataCell(Text(c.name,
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.w600))),
                      DataCell(Text(
                          AppFormatters.formatCts(c.totalCts, settings),
                          style: TextStyle(fontSize: fs - 2))),
                      DataCell(Text(AppFormatters.formatRate(c.avgRs, settings),
                          style: TextStyle(fontSize: fs - 2))),
                      DataCell(Text(
                          AppFormatters.formatAmt(c.totalAmt, settings),
                          style: TextStyle(fontSize: fs - 2))),
                      DataCell(Text(AppFormatters.formatPercent(share),
                          style: TextStyle(fontSize: fs - 2))),
                    ]);
                  }),
                  DataRow(
                    color: WidgetStatePropertyAll(theme
                        .colorScheme.primaryContainer
                        .withValues(alpha: 0.35)),
                    cells: [
                      DataCell(Text('TOTAL',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(AppFormatters.formatCts(grandCts, settings),
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(
                          AppFormatters.formatRate(state.grandAvgRs, settings),
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(
                          AppFormatters.formatAmt(
                              state.grandTotalAmt, settings),
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(grandCts == 0.0 ? '0.00%' : '100.00%',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGroupHeaderRow(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    double w1,
    double w2,
    double w3,
    double w4,
    double wSum,
    double delW,
  ) {
    final headerBg = theme.colorScheme.primary;
    final headerFg = theme.colorScheme.onPrimary;

    Widget box(double w, String text, {Color? bg}) => Container(
          width: w,
          height: 30 * _zoomScale,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg ?? headerBg,
            border: Border(
              right: BorderSide(color: headerFg.withValues(alpha: 0.3)),
              bottom: BorderSide(color: headerFg.withValues(alpha: 0.3)),
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: headerFg,
              fontWeight: FontWeight.bold,
              fontSize: fs - (1 * _zoomScale),
            ),
            overflow: TextOverflow.ellipsis,
          ),
        );

    return Row(
      children: [
        InkWell(
          onTap: () => _renameCategoryDialog(cat),
          child: Container(
            width: srW,
            height: 30 * _zoomScale,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: headerBg,
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                cat.name,
                style: TextStyle(
                  color: headerFg,
                  fontWeight: FontWeight.bold,
                  fontSize: fs - (1 * _zoomScale),
                ),
              ),
            ),
          ),
        ),
        box(w1, settings.lot1Name),
        box(w2, settings.lot2Name),
        box(w3, settings.lot3Name, bg: Colors.green.shade800),
        box(w4, settings.lot4Name, bg: Colors.red.shade800),
        box(wSum, 'Row Summary (${cat.name})'),
        Container(
          width: delW,
          height: 30 * _zoomScale,
          color: headerBg,
          child: PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            icon: Icon(Icons.more_vert,
                size: 16 * _zoomScale, color: headerFg),
            tooltip: 'Category Options',
            onSelected: (val) {
              if (val == 'rename') {
                _renameCategoryDialog(cat);
              } else if (val == 'delete') {
                _confirmDeleteCategory(cat);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'rename', child: Text('Rename Size')),
              if (widget.appState.categories.length > 1)
                const PopupMenuItem(
                  value: 'delete',
                  child:
                      Text('Delete Size', style: TextStyle(color: Colors.red)),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSubHeaderRow(
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    _LotColumnMetrics m1,
    _LotColumnMetrics m2,
    _LotColumnMetrics m3,
    _LotColumnMetrics m4,
    _SummaryColumnMetrics mSum,
    double delW,
  ) {
    final sfs = fs - (2 * _zoomScale);
    final bg = theme.colorScheme.surfaceContainerHighest;
    final gap = 6.0 * _zoomScale;

    Widget triHeader(_LotColumnMetrics m, {bool hasAction = false}) =>
        Container(
          width: m.totalW,
          height: 26 * _zoomScale,
          padding: EdgeInsets.symmetric(horizontal: 6 * _zoomScale),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              right: BorderSide(color: theme.dividerColor),
              bottom: BorderSide(color: theme.dividerColor, width: 1.5),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: m.ctsW,
                child: Text('Cts',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: m.rsW,
                child: Text(settings.currencySymbol,
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: m.amtW,
                child: Text('Amt',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              if (hasAction) const Spacer(),
            ],
          ),
        );

    return Row(
      children: [
        Container(
          width: srW,
          height: 26 * _zoomScale,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              right: BorderSide(color: theme.dividerColor),
              bottom: BorderSide(color: theme.dividerColor, width: 1.5),
            ),
          ),
          child: Text('Sr',
              style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
        ),
        triHeader(m1),
        triHeader(m2),
        triHeader(m3, hasAction: true),
        triHeader(m4, hasAction: true),
        Container(
          width: mSum.totalW,
          height: 26 * _zoomScale,
          padding: EdgeInsets.symmetric(horizontal: 8 * _zoomScale),
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              right: BorderSide(color: theme.dividerColor),
              bottom: BorderSide(color: theme.dividerColor, width: 1.5),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: mSum.ctsW,
                child: Text('Cts',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: mSum.avgW,
                child: Text('Avg',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: mSum.amtW,
                child: Text('Amt',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              SizedBox(width: gap),
              SizedBox(
                width: mSum.pctW,
                child: Text('%',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        Container(
          width: delW,
          height: 26 * _zoomScale,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              bottom: BorderSide(color: theme.dividerColor, width: 1.5),
            ),
          ),
          child: Icon(Icons.delete_outline, size: 14 * _zoomScale),
        ),
      ],
    );
  }

  Widget _buildDataRow(
    SizeCategory cat,
    SheetRowData row,
    int rowIdx,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    _LotColumnMetrics m1,
    _LotColumnMetrics m2,
    _LotColumnMetrics m3,
    _LotColumnMetrics m4,
    _SummaryColumnMetrics mSum,
    double delW,
  ) {
    final rowBg = rowIdx.isEven
        ? theme.colorScheme.surface
        : theme.colorScheme.surfaceContainerLowest;
    final catCts = cat.totalCts;
    final rowShare = catCts == 0.0 ? 0.0 : (row.totalCts / catCts);
    final gap = 6.0 * _zoomScale;

    Widget directCell(int lotIdx, SubLotData lot, _LotColumnMetrics m) {
      final hasVal =
          lot.cts.abs() > 1e-9 || lot.rs.abs() > 1e-9 || lot.amt.abs() > 1e-9;
      return InkWell(
        onTap: () => _editDirectLot(cat, row, lotIdx),
        child: Container(
          width: m.totalW,
          padding: EdgeInsets.symmetric(
              horizontal: 6 * _zoomScale, vertical: 3 * _zoomScale),
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: theme.dividerColor)),
          ),
          child: hasVal
              ? Row(
                  children: [
                    SizedBox(
                      width: m.ctsW,
                      child: Text(
                        AppFormatters.formatCts(lot.cts, settings),
                        textAlign: TextAlign.right,
                        softWrap: false,
                        style: TextStyle(fontSize: fs - (1 * _zoomScale)),
                      ),
                    ),
                    SizedBox(width: gap),
                    SizedBox(
                      width: m.rsW,
                      child: Text(
                        AppFormatters.formatRate(lot.rs, settings),
                        textAlign: TextAlign.right,
                        softWrap: false,
                        style: TextStyle(fontSize: fs - (1 * _zoomScale)),
                      ),
                    ),
                    SizedBox(width: gap),
                    SizedBox(
                      width: m.amtW,
                      child: Text(
                        AppFormatters.formatAmt(lot.amt, settings),
                        textAlign: TextAlign.right,
                        softWrap: false,
                        style: TextStyle(
                          fontSize: fs - (1 * _zoomScale),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                )
              : Center(
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: 8 * _zoomScale,
                      vertical: 2 * _zoomScale,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(4 * _zoomScale),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      '+ Enter',
                      style: TextStyle(
                        fontSize: (fs - 2).clamp(7.0, 14.0),
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
        ),
      );
    }

    return Container(
      constraints: BoxConstraints(minHeight: 26 * _zoomScale),
      decoration: BoxDecoration(
        color: rowBg,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: srW,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.4),
                border: Border(right: BorderSide(color: theme.dividerColor)),
              ),
              child: Text(
                '${row.srNo}',
                style: TextStyle(
                    fontSize: fs - (1 * _zoomScale),
                    fontWeight: FontWeight.bold),
              ),
            ),
            directCell(1, row.lot1, m1),
            directCell(2, row.lot2, m2),
            ActionLotCell(
              key: ValueKey('grid_${cat.id}_${row.id}_lot3'),
              lot: row.lot3,
              settings: settings,
              isRemove: false,
              width: m3.totalW,
              ctsW: m3.ctsW,
              rsW: m3.rsW,
              amtW: m3.amtW,
              zoomScale: _zoomScale,
              onActionTap: () => _openActionLotDialog(cat, row, false),
              onDirectEdit: () => _editDirectLot(cat, row, 3),
            ),
            ActionLotCell(
              key: ValueKey('grid_${cat.id}_${row.id}_lot4'),
              lot: row.lot4,
              settings: settings,
              isRemove: true,
              width: m4.totalW,
              ctsW: m4.ctsW,
              rsW: m4.rsW,
              amtW: m4.amtW,
              zoomScale: _zoomScale,
              onActionTap: () => _openActionLotDialog(cat, row, true),
              onDirectEdit: () => _editDirectLot(cat, row, 4),
            ),
            Container(
              width: mSum.totalW,
              padding: EdgeInsets.symmetric(horizontal: 8 * _zoomScale),
              decoration: BoxDecoration(
                color:
                    theme.colorScheme.primaryContainer.withValues(alpha: 0.14),
                border: Border(right: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: mSum.ctsW,
                    child: Text(
                      AppFormatters.formatCts(row.totalCts, settings),
                      textAlign: TextAlign.right,
                      softWrap: false,
                      style: TextStyle(
                          fontSize: fs - (1 * _zoomScale),
                          fontWeight: FontWeight.w600),
                    ),
                  ),
                  SizedBox(width: gap),
                  SizedBox(
                    width: mSum.avgW,
                    child: Text(
                      AppFormatters.formatRate(row.avgRs, settings),
                      textAlign: TextAlign.right,
                      softWrap: false,
                      style: TextStyle(fontSize: fs - (1 * _zoomScale)),
                    ),
                  ),
                  SizedBox(width: gap),
                  SizedBox(
                    width: mSum.amtW,
                    child: Text(
                      AppFormatters.formatAmt(row.totalAmt, settings),
                      textAlign: TextAlign.right,
                      softWrap: false,
                      style: TextStyle(
                          fontSize: fs - (1 * _zoomScale),
                          fontWeight: FontWeight.bold),
                    ),
                  ),
                  SizedBox(width: gap),
                  SizedBox(
                    width: mSum.pctW,
                    child: Text(
                      AppFormatters.formatPercent(rowShare),
                      textAlign: TextAlign.right,
                      softWrap: false,
                      style: TextStyle(fontSize: fs - (2 * _zoomScale)),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: delW,
              child: PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                tooltip: 'Row Actions',
                icon: Icon(
                  Icons.more_vert,
                  size: 15 * _zoomScale,
                  color: theme.hintColor,
                ),
                onSelected: (val) async {
                  if (val == 'duplicate') {
                    await widget.appState.duplicateRow(cat.id, row.id);
                    _showUndoSnackBar('Duplicated Row #${row.srNo}');
                  } else if (val == 'delete') {
                    await _confirmDeleteRow(cat, row);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(
                    value: 'duplicate',
                    child: Row(
                      children: [
                        Icon(Icons.copy_all_outlined, size: 18),
                        SizedBox(width: 8),
                        Text('Duplicate Row'),
                      ],
                    ),
                  ),
                  if (cat.rows.length > 1)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline,
                              size: 18, color: Colors.red),
                          SizedBox(width: 8),
                          Text('Delete Row',
                              style: TextStyle(color: Colors.red)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTotalFooterRow(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    _LotColumnMetrics m1,
    _LotColumnMetrics m2,
    _LotColumnMetrics m3,
    _LotColumnMetrics m4,
    _SummaryColumnMetrics mSum,
    double delW,
  ) {
    final sfs = fs - (1 * _zoomScale);
    final bg = theme.colorScheme.primaryContainer.withValues(alpha: 0.45);
    final gap = 6.0 * _zoomScale;

    Widget lotSum(_LotColumnMetrics m, int lotIdx) {
      final c = cat.sumLotCts(lotIdx);
      final a = cat.sumLotAmt(lotIdx);
      return Container(
        width: m.totalW,
        padding: EdgeInsets.symmetric(
            horizontal: 6 * _zoomScale, vertical: 8 * _zoomScale),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: theme.dividerColor)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: m.ctsW,
              child: Text(
                AppFormatters.formatCts(c, settings),
                textAlign: TextAlign.right,
                softWrap: false,
                style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
              ),
            ),
            SizedBox(width: gap + m.rsW + gap),
            SizedBox(
              width: m.amtW,
              child: Text(
                AppFormatters.formatAmt(a, settings),
                textAlign: TextAlign.right,
                softWrap: false,
                style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: theme.colorScheme.primary, width: 1.5),
          bottom: BorderSide(color: theme.dividerColor),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: srW,
            padding: EdgeInsets.symmetric(vertical: 8 * _zoomScale),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text('TOT',
                style: TextStyle(
                    fontSize: sfs - (1 * _zoomScale),
                    fontWeight: FontWeight.bold)),
          ),
          lotSum(m1, 1),
          lotSum(m2, 2),
          lotSum(m3, 3),
          lotSum(m4, 4),
          Container(
            width: mSum.totalW,
            padding: EdgeInsets.symmetric(
                horizontal: 8 * _zoomScale, vertical: 8 * _zoomScale),
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: mSum.ctsW,
                  child: Text(
                    AppFormatters.formatCts(cat.totalCts, settings),
                    textAlign: TextAlign.right,
                    softWrap: false,
                    style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(width: gap),
                SizedBox(
                  width: mSum.avgW,
                  child: Text(
                    AppFormatters.formatRate(cat.avgRs, settings),
                    textAlign: TextAlign.right,
                    softWrap: false,
                    style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(width: gap),
                SizedBox(
                  width: mSum.amtW,
                  child: Text(
                    AppFormatters.formatAmt(cat.totalAmt, settings),
                    textAlign: TextAlign.right,
                    softWrap: false,
                    style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
                  ),
                ),
                SizedBox(width: gap),
                SizedBox(
                  width: mSum.pctW,
                  child: Text(
                    cat.totalCts == 0.0 ? '0.00%' : '100.00%',
                    textAlign: TextAlign.right,
                    softWrap: false,
                    style: TextStyle(
                        fontSize: sfs - (1 * _zoomScale),
                        fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: delW),
        ],
      ),
    );
  }

  Widget _buildAvgFooterRow(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    _LotColumnMetrics m1,
    _LotColumnMetrics m2,
    _LotColumnMetrics m3,
    _LotColumnMetrics m4,
    _SummaryColumnMetrics mSum,
    double delW,
  ) {
    final sfs = fs - (1 * _zoomScale);
    final bg = theme.colorScheme.secondaryContainer.withValues(alpha: 0.35);

    Widget lotAvg(double w, int lotIdx) {
      final avg = cat.avgLotRs(lotIdx);
      return Container(
        width: w,
        padding: EdgeInsets.symmetric(
            horizontal: 6 * _zoomScale, vertical: 7 * _zoomScale),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: theme.dividerColor)),
        ),
        child: Text(
          'Avg: ${AppFormatters.formatRate(avg, settings)}',
          softWrap: false,
          style: TextStyle(fontSize: sfs, fontWeight: FontWeight.w600),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.primary, width: 1.5),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: srW,
            padding: EdgeInsets.symmetric(vertical: 7 * _zoomScale),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text('AVG',
                style: TextStyle(
                    fontSize: sfs - (1 * _zoomScale),
                    fontWeight: FontWeight.bold)),
          ),
          lotAvg(m1.totalW, 1),
          lotAvg(m2.totalW, 2),
          lotAvg(m3.totalW, 3),
          lotAvg(m4.totalW, 4),
          Container(
            width: mSum.totalW,
            padding: EdgeInsets.symmetric(
                horizontal: 8 * _zoomScale, vertical: 7 * _zoomScale),
            alignment: Alignment.centerRight,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text(
              'Block Avg: ${AppFormatters.formatRate(cat.avgRs, settings)}',
              softWrap: false,
              style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
            ),
          ),
          SizedBox(width: delW),
        ],
      ),
    );
  }
}

class _StickyCategoryHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;

  const _StickyCategoryHeaderDelegate({
    required this.height,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(_StickyCategoryHeaderDelegate oldDelegate) {
    return oldDelegate.height != height || oldDelegate.child != child;
  }
}
