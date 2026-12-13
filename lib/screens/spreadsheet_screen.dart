import 'package:flutter/material.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';
import '../widgets/action_lot_cell.dart';
import '../widgets/edit_lot_dialog.dart';
import '../widgets/lot_action_dialog.dart';

class SpreadsheetScreen extends StatefulWidget {
  final AppState appState;
  const SpreadsheetScreen({super.key, required this.appState});

  @override
  State<SpreadsheetScreen> createState() => _SpreadsheetScreenState();
}

class _SpreadsheetScreenState extends State<SpreadsheetScreen> {
  double _zoomScale = 0.85; // Clean default zoom so more columns fit immediately
  final ScrollController _verticalCtrl = ScrollController();
  final ScrollController _horizontalCtrl = ScrollController();

  @override
  void dispose() {
    _verticalCtrl.dispose();
    _horizontalCtrl.dispose();
    super.dispose();
  }

  Future<void> _editDirectLot(
    SizeCategory cat,
    SheetRowData row,
    int lotIndex,
  ) async {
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
    if (res == null) return;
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
  }

  Future<void> _openActionLotDialog(
    SizeCategory cat,
    SheetRowData row,
    bool isRemove,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => LotActionDialog(
        categoryName: cat.name,
        rowSrNo: row.srNo,
        lotName: isRemove
            ? widget.appState.settings.lot4Name
            : widget.appState.settings.lot3Name,
        currentLot: isRemove ? row.lot4 : row.lot3,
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
    }
  }

  Future<void> _addCategoryDialog() async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Size Category'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Size Name (e.g. +9, -11, +6.5-9)',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    ctrl.dispose();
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

    final fs = settings.fontSize * _zoomScale;
    final scale = (settings.fontSize / 14.0) * _zoomScale;
    final srW = 46.0 * scale;
    final directLotW = 220.0 * scale;
    final actionLotW = 260.0 * scale;
    final totalBlockW = 280.0 * scale;
    final delW = 44.0 * scale;
    final totalGridW =
        srW + (directLotW * 2) + (actionLotW * 2) + totalBlockW + delW;

    return Scrollbar(
      controller: _verticalCtrl,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _verticalCtrl,
        padding: const EdgeInsets.only(bottom: 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Grand Summary Table (Scrolls naturally with the page)
            _buildGrandSummaryCard(state, settings, theme),

            // 2. Zoom Controls & Add Size Toolbar
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: theme.dividerColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.zoom_in, size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline, size: 20),
                    tooltip: 'Zoom Out',
                    visualDensity: VisualDensity.compact,
                    onPressed: _zoomOut,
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
                    onPressed: _zoomIn,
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
            ),

            // 3. ALL Size Categories in continuous Excel Grid format
            Scrollbar(
              controller: _horizontalCtrl,
              thumbVisibility: true,
              child: SingleChildScrollView(
                controller: _horizontalCtrl,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: totalGridW,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final cat in state.categories) ...[
                        const SizedBox(height: 10),
                        _buildCategoryExcelBlock(
                          cat,
                          settings,
                          theme,
                          fs,
                          srW,
                          directLotW,
                          actionLotW,
                          totalBlockW,
                          delW,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCategoryExcelBlock(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildGroupHeaderRow(
          settings,
          theme,
          fs,
          srW,
          directLotW,
          actionLotW,
          totalBlockW,
          delW,
          cat.name,
        ),
        _buildSubHeaderRow(
          settings,
          theme,
          fs,
          srW,
          directLotW,
          actionLotW,
          totalBlockW,
          delW,
        ),
        for (int i = 0; i < cat.rows.length; i++)
          _buildDataRow(
            cat,
            cat.rows[i],
            i,
            settings,
            theme,
            fs,
            srW,
            directLotW,
            actionLotW,
            totalBlockW,
            delW,
          ),
        _buildTotalFooterRow(
          cat,
          settings,
          theme,
          fs,
          srW,
          directLotW,
          actionLotW,
          totalBlockW,
          delW,
        ),
        _buildAvgFooterRow(
          cat,
          settings,
          theme,
          fs,
          srW,
          directLotW,
          actionLotW,
          totalBlockW,
          delW,
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
          child: OutlinedButton.icon(
            onPressed: () => widget.appState.addRow(cat.id),
            icon: const Icon(Icons.add_circle_outline, size: 18),
            label: Text('Add New Row to ${cat.name}'),
          ),
        ),
      ],
    );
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
                Text(
                  'Grand Summary (All Sizes)',
                  style: TextStyle(
                    fontSize: fs,
                    fontWeight: FontWeight.bold,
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
                      DataCell(Text('100.00%',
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
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
    String catName,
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
              fontSize: fs - 1,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        );

    return Row(
      children: [
        box(srW, catName),
        box(directLotW, settings.lot1Name),
        box(directLotW, settings.lot2Name),
        box(actionLotW, settings.lot3Name, bg: Colors.green.shade800),
        box(actionLotW, settings.lot4Name, bg: Colors.red.shade800),
        box(totalBlockW, 'Row Summary ($catName)'),
        box(delW, ''),
      ],
    );
  }

  Widget _buildSubHeaderRow(
    AppSettings settings,
    ThemeData theme,
    double fs,
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final sfs = fs - 2;
    final bg = theme.colorScheme.surfaceContainerHighest;

    Widget triHeader(double w, {bool hasAction = false}) => Container(
          width: w,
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
              Expanded(
                flex: 3,
                child: Text('Cts',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: Text(settings.currencySymbol,
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 4,
                child: Text(hasAction ? 'Amt (✓)' : 'Amt',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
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
        triHeader(directLotW),
        triHeader(directLotW),
        triHeader(actionLotW, hasAction: true),
        triHeader(actionLotW, hasAction: true),
        Container(
          width: totalBlockW,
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
              Expanded(
                flex: 3,
                child: Text('Cts',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: Text('Avg',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 4,
                child: Text('Amt',
                    textAlign: TextAlign.right,
                    style:
                        TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 2,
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
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final rowBg = rowIdx.isEven
        ? theme.colorScheme.surface
        : theme.colorScheme.surfaceContainerLowest;
    final catCts = cat.totalCts;
    final rowShare = catCts == 0.0 ? 0.0 : (row.totalCts / catCts);

    Widget directCell(int lotIdx, SubLotData lot) {
      final hasVal = lot.cts != 0.0 || lot.rs != 0.0;
      return InkWell(
        onTap: () => _editDirectLot(cat, row, lotIdx),
        child: Container(
          width: directLotW,
          padding: EdgeInsets.symmetric(
              horizontal: 6 * _zoomScale, vertical: 7 * _zoomScale),
          decoration: BoxDecoration(
            border: Border(right: BorderSide(color: theme.dividerColor)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: Text(
                  hasVal ? AppFormatters.formatCts(lot.cts, settings) : '-',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fs - 1,
                    color: hasVal ? null : theme.hintColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 3,
                child: Text(
                  hasVal ? AppFormatters.formatRate(lot.rs, settings) : '-',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fs - 1,
                    color: hasVal ? null : theme.hintColor,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 4,
                child: Text(
                  hasVal ? AppFormatters.formatAmt(lot.amt, settings) : '-',
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: fs - 1,
                    fontWeight: hasVal ? FontWeight.w600 : FontWeight.normal,
                    color: hasVal ? null : theme.hintColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Container(
      constraints: BoxConstraints(minHeight: 40 * _zoomScale),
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
                style: TextStyle(fontSize: fs - 1, fontWeight: FontWeight.bold),
              ),
            ),
            directCell(1, row.lot1),
            directCell(2, row.lot2),
            ActionLotCell(
              key: ValueKey('grid_${cat.id}_${row.id}_lot3'),
              lot: row.lot3,
              settings: settings,
              isRemove: false,
              width: actionLotW,
              zoomScale: _zoomScale,
              onActionTap: () => _openActionLotDialog(cat, row, false),
              onDirectEdit: () => _editDirectLot(cat, row, 3),
            ),
            ActionLotCell(
              key: ValueKey('grid_${cat.id}_${row.id}_lot4'),
              lot: row.lot4,
              settings: settings,
              isRemove: true,
              width: actionLotW,
              zoomScale: _zoomScale,
              onActionTap: () => _openActionLotDialog(cat, row, true),
              onDirectEdit: () => _editDirectLot(cat, row, 4),
            ),
            Container(
              width: totalBlockW,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                color:
                    theme.colorScheme.primaryContainer.withValues(alpha: 0.14),
                border: Border(right: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      AppFormatters.formatCts(row.totalCts, settings),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: fs - 1, fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 3,
                    child: Text(
                      AppFormatters.formatRate(row.avgRs, settings),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: fs - 1),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    flex: 4,
                    child: Text(
                      AppFormatters.formatAmt(row.totalAmt, settings),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: fs - 1, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    flex: 2,
                    child: Text(
                      '${(rowShare * 100).toStringAsFixed(0)}%',
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: fs - 2),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              width: delW,
              child: IconButton(
                icon: Icon(Icons.close, size: 16 * _zoomScale),
                padding: EdgeInsets.zero,
                tooltip: 'Delete Row',
                onPressed: cat.rows.length <= 1
                    ? null
                    : () => _confirmDeleteRow(cat, row),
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
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final sfs = fs - 1;
    final bg = theme.colorScheme.primaryContainer.withValues(alpha: 0.45);

    Widget lotSum(double w, int lotIdx) {
      final c = cat.sumLotCts(lotIdx);
      final a = cat.sumLotAmt(lotIdx);
      return Container(
        width: w,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: theme.dividerColor)),
        ),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: Text(
                AppFormatters.formatCts(c, settings),
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
              ),
            ),
            const Expanded(flex: 3, child: SizedBox()),
            Expanded(
              flex: 4,
              child: Text(
                AppFormatters.formatAmt(a, settings),
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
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
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text('TOT',
                style:
                    TextStyle(fontSize: sfs - 1, fontWeight: FontWeight.bold)),
          ),
          lotSum(directLotW, 1),
          lotSum(directLotW, 2),
          lotSum(actionLotW, 3),
          lotSum(actionLotW, 4),
          Container(
            width: totalBlockW,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Text(
                    AppFormatters.formatCts(cat.totalCts, settings),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 3,
                  child: Text(
                    AppFormatters.formatRate(cat.avgRs, settings),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  flex: 4,
                  child: Text(
                    AppFormatters.formatAmt(cat.totalAmt, settings),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
                  ),
                ),
                const Expanded(flex: 2, child: SizedBox()),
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
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final sfs = fs - 1;
    final bg = theme.colorScheme.secondaryContainer.withValues(alpha: 0.35);

    Widget lotAvg(double w, int lotIdx) {
      final avg = cat.avgLotRs(lotIdx);
      return Container(
        width: w,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          border: Border(right: BorderSide(color: theme.dividerColor)),
        ),
        child: Text(
          'Avg: ${AppFormatters.formatRate(avg, settings)}',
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
            padding: const EdgeInsets.symmetric(vertical: 7),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text('AVG',
                style:
                    TextStyle(fontSize: sfs - 1, fontWeight: FontWeight.bold)),
          ),
          lotAvg(directLotW, 1),
          lotAvg(directLotW, 2),
          lotAvg(actionLotW, 3),
          lotAvg(actionLotW, 4),
          Container(
            width: totalBlockW,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            alignment: Alignment.centerRight,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text(
              'Block Avg: ${AppFormatters.formatRate(cat.avgRs, settings)}',
              style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold),
            ),
          ),
          SizedBox(width: delW),
        ],
      ),
    );
  }
}
