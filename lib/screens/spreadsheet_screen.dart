import 'package:flutter/material.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';
import '../widgets/action_lot_cell.dart';
import '../widgets/edit_lot_dialog.dart';

class SpreadsheetScreen extends StatefulWidget {
  final AppState appState;
  const SpreadsheetScreen({super.key, required this.appState});

  @override
  State<SpreadsheetScreen> createState() => _SpreadsheetScreenState();
}

class _SpreadsheetScreenState extends State<SpreadsheetScreen> {
  int _selectedCategoryIndex = 0;
  bool _showSummary = true;
  final ScrollController _horizontalCtrl = ScrollController();

  @override
  void dispose() {
    _horizontalCtrl.dispose();
    super.dispose();
  }

  SizeCategory get _currentCategory {
    final cats = widget.appState.categories;
    if (_selectedCategoryIndex >= cats.length) {
      _selectedCategoryIndex = 0;
    }
    return cats[_selectedCategoryIndex];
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
      if (mounted) {
        setState(() {
          _selectedCategoryIndex = widget.appState.categories.length - 1;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final settings = state.settings;
    final cat = _currentCategory;
    final fs = settings.fontSize;
    final theme = Theme.of(context);

    // Column widths scaled cleanly with fontSize
    final scale = fs / 14.0;
    final srW = 46.0 * scale;
    final directLotW = 210.0 * scale;
    final actionLotW = 235.0 * scale;
    final totalBlockW = 240.0 * scale;
    final delW = 44.0 * scale;
    final totalGridW =
        srW + (directLotW * 2) + (actionLotW * 2) + totalBlockW + delW;

    return Column(
      children: [
        // 1. Grand Summary Bar (Collapsible)
        _buildGrandSummaryCard(state, settings, theme),

        // 2. Category Tabs + Add Size
        Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            border: Border(
              bottom: BorderSide(color: theme.dividerColor),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (context, idx) {
                    final c = state.categories[idx];
                    final selected = idx == _selectedCategoryIndex;
                    return ChoiceChip(
                      label: Text(
                        '${c.name} (${AppFormatters.formatCts(c.totalCts, settings)})',
                        style: TextStyle(
                          fontSize: fs - 1,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _selectedCategoryIndex = idx);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(width: 6),
              TextButton.icon(
                onPressed: _addCategoryDialog,
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Add Size'),
              ),
            ],
          ),
        ),

        // 3. Excel-Style Spreadsheet Grid
        Expanded(
          child: Scrollbar(
            controller: _horizontalCtrl,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _horizontalCtrl,
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: totalGridW,
                child: Column(
                  children: [
                    // Excel Group Headers (Row 1)
                    _buildGroupHeaderRow(
                      settings,
                      theme,
                      srW,
                      directLotW,
                      actionLotW,
                      totalBlockW,
                      delW,
                      cat.name,
                    ),
                    // Excel Column Sub-Headers (Row 2)
                    _buildSubHeaderRow(
                      settings,
                      theme,
                      srW,
                      directLotW,
                      actionLotW,
                      totalBlockW,
                      delW,
                    ),
                    // Entry Rows (Scrollable vertically)
                    Expanded(
                      child: ListView.builder(
                        itemCount: cat.rows.length + 3, // rows + Total + Avg + AddRowBtn
                        itemBuilder: (context, index) {
                          if (index < cat.rows.length) {
                            final row = cat.rows[index];
                            return _buildDataRow(
                              cat,
                              row,
                              index,
                              settings,
                              theme,
                              srW,
                              directLotW,
                              actionLotW,
                              totalBlockW,
                              delW,
                            );
                          } else if (index == cat.rows.length) {
                            return _buildTotalFooterRow(
                              cat,
                              settings,
                              theme,
                              srW,
                              directLotW,
                              actionLotW,
                              totalBlockW,
                              delW,
                            );
                          } else if (index == cat.rows.length + 1) {
                            return _buildAvgFooterRow(
                              cat,
                              settings,
                              theme,
                              srW,
                              directLotW,
                              actionLotW,
                              totalBlockW,
                              delW,
                            );
                          } else {
                            return Padding(
                              padding: const EdgeInsets.all(10),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: OutlinedButton.icon(
                                  onPressed: () => state.addRow(cat.id),
                                  icon: const Icon(Icons.add_circle_outline),
                                  label: Text('Add New Row to ${cat.name}'),
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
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
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      elevation: 1,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _showSummary = !_showSummary),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.table_chart,
                      size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Grand Summary • ${AppFormatters.formatCts(grandCts, settings)} Cts  |  Avg: ${AppFormatters.formatRate(state.grandAvgRs, settings)}  |  Total: ${AppFormatters.formatAmt(state.grandTotalAmt, settings)}',
                      style: TextStyle(
                        fontSize: fs,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(_showSummary ? Icons.expand_less : Icons.expand_more),
                ],
              ),
            ),
          ),
          if (_showSummary)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: DataTable(
                headingRowHeight: 30,
                dataRowMinHeight: 28,
                dataRowMaxHeight: 32,
                columnSpacing: 18,
                border: TableBorder.all(
                    color: theme.dividerColor.withValues(alpha: 0.5)),
                columns: [
                  DataColumn(
                      label: Text('Size',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('Cts',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('Avg Rate',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('Total Amt',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                  DataColumn(
                      numeric: true,
                      label: Text('%',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                ],
                rows: [
                  ...state.categories.map((c) {
                    final share = grandCts == 0 ? 0.0 : (c.totalCts / grandCts);
                    return DataRow(cells: [
                      DataCell(Text(c.name,
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.w600))),
                      DataCell(Text(AppFormatters.formatCts(c.totalCts, settings),
                          style: TextStyle(fontSize: fs - 1))),
                      DataCell(Text(AppFormatters.formatRate(c.avgRs, settings),
                          style: TextStyle(fontSize: fs - 1))),
                      DataCell(Text(AppFormatters.formatAmt(c.totalAmt, settings),
                          style: TextStyle(fontSize: fs - 1))),
                      DataCell(Text(AppFormatters.formatPercent(share),
                          style: TextStyle(fontSize: fs - 1))),
                    ]);
                  }),
                  DataRow(
                    color: WidgetStatePropertyAll(
                        theme.colorScheme.primaryContainer.withValues(alpha: 0.35)),
                    cells: [
                      DataCell(Text('TOTAL',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                      DataCell(Text(
                          AppFormatters.formatCts(grandCts, settings),
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                      DataCell(Text(
                          AppFormatters.formatRate(state.grandAvgRs, settings),
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                      DataCell(Text(
                          AppFormatters.formatAmt(state.grandTotalAmt, settings),
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                      DataCell(Text('100.00%',
                          style: TextStyle(
                              fontSize: fs - 1, fontWeight: FontWeight.bold))),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildGroupHeaderRow(
    AppSettings settings,
    ThemeData theme,
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
    String catName,
  ) {
    final fs = settings.fontSize;
    final headerBg = theme.colorScheme.primary;
    final headerFg = theme.colorScheme.onPrimary;

    Widget box(double w, String text, {Color? bg}) => Container(
          width: w,
          height: 30,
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
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final fs = settings.fontSize - 2;
    final bg = theme.colorScheme.surfaceContainerHighest;

    Widget triHeader(double w, {bool hasAction = false}) => Container(
          width: w,
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 6),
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
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                flex: 3,
                child: Text(settings.currencySymbol,
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                flex: 4,
                child: Text(hasAction ? 'Amt (✓)' : 'Amt',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        );

    return Row(
      children: [
        Container(
          width: srW,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              right: BorderSide(color: theme.dividerColor),
              bottom: BorderSide(color: theme.dividerColor, width: 1.5),
            ),
          ),
          child: Text('Sr',
              style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
        ),
        triHeader(directLotW),
        triHeader(directLotW),
        triHeader(actionLotW, hasAction: true),
        triHeader(actionLotW, hasAction: true),
        Container(
          width: totalBlockW,
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 6),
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
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                flex: 3,
                child: Text('Avg',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                flex: 4,
                child: Text('Amt',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
              Expanded(
                flex: 2,
                child: Text('%',
                    textAlign: TextAlign.right,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
        Container(
          width: delW,
          height: 26,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            border: Border(
              bottom: BorderSide(color: theme.dividerColor, width: 1.5),
            ),
          ),
          child: const Icon(Icons.delete_outline, size: 14),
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
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final fs = settings.fontSize;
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
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: theme.dividerColor),
            ),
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
      constraints: const BoxConstraints(minHeight: 66),
      decoration: BoxDecoration(
        color: rowBg,
        border: Border(bottom: BorderSide(color: theme.dividerColor)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Sr No
            Container(
              width: srW,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                border: Border(right: BorderSide(color: theme.dividerColor)),
              ),
              child: Text(
                '${row.srNo}',
                style: TextStyle(fontSize: fs - 1, fontWeight: FontWeight.bold),
              ),
            ),
            // Lot 1 & Lot 2 (Entry + Update)
            directCell(1, row.lot1),
            directCell(2, row.lot2),
            // Lot 3 (+ Add)
            ActionLotCell(
              key: ValueKey('${cat.id}_${row.id}_lot3'),
              lot: row.lot3,
              settings: settings,
              isRemove: false,
              width: actionLotW,
              onApply: (cts, rs) => widget.appState.addToLot3(
                categoryId: cat.id,
                rowId: row.id,
                cts: cts,
                rs: rs,
              ),
              onDirectEdit: () => _editDirectLot(cat, row, 3),
            ),
            // Lot 4 (- Remove)
            ActionLotCell(
              key: ValueKey('${cat.id}_${row.id}_lot4'),
              lot: row.lot4,
              settings: settings,
              isRemove: true,
              width: actionLotW,
              onApply: (cts, rs) => widget.appState.removeFromLot4(
                categoryId: cat.id,
                rowId: row.id,
                cts: cts,
                rs: rs,
              ),
              onDirectEdit: () => _editDirectLot(cat, row, 4),
            ),
            // Row Totals
            Container(
              width: totalBlockW,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.14),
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
                  Expanded(
                    flex: 3,
                    child: Text(
                      AppFormatters.formatRate(row.avgRs, settings),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: fs - 1),
                    ),
                  ),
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
            // Delete row button
            SizedBox(
              width: delW,
              child: IconButton(
                icon: const Icon(Icons.close, size: 16),
                tooltip: 'Delete Row',
                onPressed: cat.rows.length <= 1
                    ? null
                    : () => widget.appState.deleteRow(cat.id, row.id),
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
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final fs = settings.fontSize - 1;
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
                style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
              ),
            ),
            const Expanded(flex: 3, child: SizedBox()),
            Expanded(
              flex: 4,
              child: Text(
                AppFormatters.formatAmt(a, settings),
                textAlign: TextAlign.right,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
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
                style: TextStyle(fontSize: fs - 1, fontWeight: FontWeight.bold)),
          ),
          lotSum(directLotW, 1),
          lotSum(directLotW, 2),
          lotSum(actionLotW, 3),
          lotSum(actionLotW, 4),
          Container(
            width: totalBlockW,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    AppFormatters.formatRate(cat.avgRs, settings),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    AppFormatters.formatAmt(cat.totalAmt, settings),
                    textAlign: TextAlign.right,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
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
    double srW,
    double directLotW,
    double actionLotW,
    double totalBlockW,
    double delW,
  ) {
    final fs = settings.fontSize - 1;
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
          style: TextStyle(fontSize: fs, fontWeight: FontWeight.w600),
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
                style: TextStyle(fontSize: fs - 1, fontWeight: FontWeight.bold)),
          ),
          lotAvg(directLotW, 1),
          lotAvg(directLotW, 2),
          lotAvg(actionLotW, 3),
          lotAvg(actionLotW, 4),
          Container(
            width: totalBlockW,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            alignment: Alignment.centerRight,
            decoration: BoxDecoration(
              border: Border(right: BorderSide(color: theme.dividerColor)),
            ),
            child: Text(
              'Block Avg: ${AppFormatters.formatRate(cat.avgRs, settings)}',
              style: TextStyle(fontSize: fs, fontWeight: FontWeight.bold),
            ),
          ),
          SizedBox(width: delW),
        ],
      ),
    );
  }
}
