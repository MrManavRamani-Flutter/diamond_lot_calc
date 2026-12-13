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
  bool _showSummary = false; // Collapsed by default so grid/cards get max space
  bool _isCardView = true; // Mobile-friendly Card View by default; toggleable to Excel Grid
  double _zoomScale = 1.0; // 0.6 to 1.4 for Excel Grid zoom in / zoom out
  final ScrollController _horizontalCtrl = ScrollController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // On wide desktop screens (>900px), default to Excel Grid View on first build
    final width = MediaQuery.sizeOf(context).width;
    if (width >= 900 && _zoomScale == 1.0) {
      // Keep user toggleable; no forced override after init
    }
  }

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

  void _zoomIn() {
    setState(() {
      _zoomScale = (_zoomScale + 0.15).clamp(0.55, 1.5);
    });
  }

  void _zoomOut() {
    setState(() {
      _zoomScale = (_zoomScale - 0.15).clamp(0.55, 1.5);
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
    final cat = _currentCategory;
    final fs = settings.fontSize;
    final theme = Theme.of(context);

    return Column(
      children: [
        // 1. Grand Summary Bar (Collapsible, clean fit)
        _buildGrandSummaryCard(state, settings, theme),

        // 2. Category Tabs + Add Size
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color:
                theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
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
                          fontSize: fs - 2,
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
              IconButton(
                onPressed: _addCategoryDialog,
                icon: const Icon(Icons.add_circle_outline, size: 20),
                tooltip: 'Add New Size Category',
              ),
            ],
          ),
        ),

        // 3. View Switcher + Zoom Controls Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
          ),
          child: Row(
            children: [
              SegmentedButton<bool>(
                style: SegmentedButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  textStyle: TextStyle(fontSize: fs - 2),
                ),
                segments: const [
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.view_agenda_outlined, size: 16),
                    label: Text('Cards'),
                  ),
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.table_chart_outlined, size: 16),
                    label: Text('Excel Grid'),
                  ),
                ],
                selected: {_isCardView},
                onSelectionChanged: (v) {
                  setState(() => _isCardView = v.first);
                },
              ),
              const Spacer(),
              if (!_isCardView) ...[
                IconButton(
                  icon: const Icon(Icons.zoom_out, size: 20),
                  tooltip: 'Zoom Out',
                  visualDensity: VisualDensity.compact,
                  onPressed: _zoomOut,
                ),
                InkWell(
                  onTap: _resetZoom,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    child: Text(
                      '${(_zoomScale * 100).round()}%',
                      style: TextStyle(
                        fontSize: fs - 2,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.zoom_in, size: 20),
                  tooltip: 'Zoom In',
                  visualDensity: VisualDensity.compact,
                  onPressed: _zoomIn,
                ),
              ] else
                Text(
                  'Tot: ${AppFormatters.formatCts(cat.totalCts, settings)} Cts',
                  style: TextStyle(
                    fontSize: fs - 1,
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                ),
            ],
          ),
        ),

        // 4. Main Content: Card View (No Horizontal Scroll) OR Excel Grid View (With Zoom)
        Expanded(
          child: _isCardView
              ? _buildCardView(cat, settings, theme)
              : _buildExcelGridView(cat, settings, theme),
        ),
      ],
    );
  }

  /// Mobile-friendly Card View: zero horizontal scrolling, clean 2x2 lot layout
  Widget _buildCardView(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
  ) {
    final fs = settings.fontSize;
    final catCts = cat.totalCts;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 20),
      itemCount: cat.rows.length + 2, // rows + Category Totals Card + AddRow
      itemBuilder: (context, idx) {
        if (idx < cat.rows.length) {
          final row = cat.rows[idx];
          final share = catCts == 0.0 ? 0.0 : (row.totalCts / catCts);

          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            elevation: 1,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Row Header: Sr No + Row Summary + Delete
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor: theme.colorScheme.primaryContainer,
                        child: Text(
                          '${row.srNo}',
                          style: TextStyle(
                            fontSize: fs - 2,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${AppFormatters.formatCts(row.totalCts, settings)} Cts  •  Avg ${AppFormatters.formatRate(row.avgRs, settings)}',
                          style: TextStyle(
                            fontSize: fs - 1,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        AppFormatters.formatAmt(row.totalAmt, settings),
                        style: TextStyle(
                          fontSize: fs,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${(share * 100).toStringAsFixed(0)}%',
                          style: TextStyle(
                            fontSize: fs - 3,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (cat.rows.length > 1)
                        IconButton(
                          icon: const Icon(Icons.delete_outline, size: 18),
                          visualDensity: VisualDensity.compact,
                          tooltip: 'Delete Row',
                          onPressed: () =>
                              widget.appState.deleteRow(cat.id, row.id),
                        ),
                    ],
                  ),
                  const Divider(height: 14),
                  // Lot 1 & Lot 2 (Side by Side)
                  Row(
                    children: [
                      Expanded(
                        child: _cardDirectLotTile(
                          cat,
                          row,
                          1,
                          settings.lot1Name,
                          row.lot1,
                          settings,
                          theme,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _cardDirectLotTile(
                          cat,
                          row,
                          2,
                          settings.lot2Name,
                          row.lot2,
                          settings,
                          theme,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Lot 3 (+ Add) & Lot 4 (- Remove)
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(
                          color: Colors.green.withValues(alpha: 0.35)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                          child: Text(
                            settings.lot3Name,
                            style: TextStyle(
                              fontSize: fs - 3,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade700,
                            ),
                          ),
                        ),
                        ActionLotCell(
                          key: ValueKey('card_${cat.id}_${row.id}_lot3'),
                          lot: row.lot3,
                          settings: settings,
                          isRemove: false,
                          width: double.infinity,
                          onApply: (cts, rs) => widget.appState.addToLot3(
                            categoryId: cat.id,
                            rowId: row.id,
                            cts: cts,
                            rs: rs,
                          ),
                          onDirectEdit: () => _editDirectLot(cat, row, 3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      border:
                          Border.all(color: Colors.red.withValues(alpha: 0.35)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                          child: Text(
                            settings.lot4Name,
                            style: TextStyle(
                              fontSize: fs - 3,
                              fontWeight: FontWeight.bold,
                              color: Colors.red.shade700,
                            ),
                          ),
                        ),
                        ActionLotCell(
                          key: ValueKey('card_${cat.id}_${row.id}_lot4'),
                          lot: row.lot4,
                          settings: settings,
                          isRemove: true,
                          width: double.infinity,
                          onApply: (cts, rs) => widget.appState.removeFromLot4(
                            categoryId: cat.id,
                            rowId: row.id,
                            cts: cts,
                            rs: rs,
                          ),
                          onDirectEdit: () => _editDirectLot(cat, row, 4),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        } else if (idx == cat.rows.length) {
          return Card(
            color: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${cat.name} Total',
                          style: TextStyle(
                              fontSize: fs, fontWeight: FontWeight.bold)),
                      Text(
                        '${AppFormatters.formatCts(cat.totalCts, settings)} Cts • Avg ${AppFormatters.formatRate(cat.avgRs, settings)}',
                        style: TextStyle(fontSize: fs - 1),
                      ),
                    ],
                  ),
                  Text(
                    AppFormatters.formatAmt(cat.totalAmt, settings),
                    style: TextStyle(
                      fontSize: fs + 1,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
          );
        } else {
          return Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton.icon(
              onPressed: () => widget.appState.addRow(cat.id),
              icon: const Icon(Icons.add_circle_outline),
              label: Text('Add New Row to ${cat.name}'),
            ),
          );
        }
      },
    );
  }

  Widget _cardDirectLotTile(
    SizeCategory cat,
    SheetRowData row,
    int lotIdx,
    String title,
    SubLotData lot,
    AppSettings settings,
    ThemeData theme,
  ) {
    final fs = settings.fontSize;
    final hasVal = lot.cts != 0.0 || lot.rs != 0.0;

    return InkWell(
      onTap: () => _editDirectLot(cat, row, lotIdx),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: theme.dividerColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: fs - 3,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.edit_outlined, size: 14, color: theme.hintColor),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              hasVal
                  ? '${AppFormatters.formatCts(lot.cts, settings)} Cts × ${AppFormatters.formatRate(lot.rs, settings)}'
                  : 'Tap to enter',
              style: TextStyle(
                fontSize: fs - 2,
                color: hasVal ? null : theme.hintColor,
              ),
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 2),
            Text(
              hasVal ? AppFormatters.formatAmt(lot.amt, settings) : '-',
              style: TextStyle(
                fontSize: fs - 1,
                fontWeight: FontWeight.bold,
                color: hasVal ? null : theme.hintColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Classic Excel Grid View with Zoom In / Zoom Out support
  Widget _buildExcelGridView(
    SizeCategory cat,
    AppSettings settings,
    ThemeData theme,
  ) {
    final fs = settings.fontSize * _zoomScale;
    final scale = fs / 14.0;
    final srW = 46.0 * scale;
    final directLotW = 225.0 * scale;
    final actionLotW = 245.0 * scale;
    final totalBlockW = 280.0 * scale; // Wider so Avg & Amt never touch!
    final delW = 44.0 * scale;
    final totalGridW =
        srW + (directLotW * 2) + (actionLotW * 2) + totalBlockW + delW;

    return Scrollbar(
      controller: _horizontalCtrl,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _horizontalCtrl,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: totalGridW,
          child: Column(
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
              Expanded(
                child: ListView.builder(
                  itemCount: cat.rows.length + 3,
                  itemBuilder: (context, index) {
                    if (index < cat.rows.length) {
                      return _buildDataRow(
                        cat,
                        cat.rows[index],
                        index,
                        settings,
                        theme,
                        fs,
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
                        fs,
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
                        fs,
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
                            onPressed: () => widget.appState.addRow(cat.id),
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
      margin: const EdgeInsets.fromLTRB(8, 6, 8, 4),
      elevation: 1,
      child: Column(
        children: [
          InkWell(
            onTap: () => setState(() => _showSummary = !_showSummary),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(
                children: [
                  Icon(Icons.analytics_outlined,
                      size: 18, color: theme.colorScheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${AppFormatters.formatCts(grandCts, settings)} Cts  •  Avg ${AppFormatters.formatRate(state.grandAvgRs, settings)}  •  ${AppFormatters.formatAmt(state.grandTotalAmt, settings)}',
                      style: TextStyle(
                        fontSize: fs - 1,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(_showSummary ? Icons.expand_less : Icons.expand_more,
                      size: 20),
                ],
              ),
            ),
          ),
          if (_showSummary)
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
              child: DataTable(
                headingRowHeight: 28,
                dataRowMinHeight: 26,
                dataRowMaxHeight: 30,
                columnSpacing: 14,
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
              style: TextStyle(fontSize: sfs, fontWeight: FontWeight.bold)),
        ),
        triHeader(directLotW),
        triHeader(directLotW),
        triHeader(actionLotW, hasAction: true),
        triHeader(actionLotW, hasAction: true),
        Container(
          width: totalBlockW,
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 8),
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
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
      constraints: const BoxConstraints(minHeight: 64),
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
              onApply: (cts, rs) => widget.appState.addToLot3(
                categoryId: cat.id,
                rowId: row.id,
                cts: cts,
                rs: rs,
              ),
              onDirectEdit: () => _editDirectLot(cat, row, 3),
            ),
            ActionLotCell(
              key: ValueKey('grid_${cat.id}_${row.id}_lot4'),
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
