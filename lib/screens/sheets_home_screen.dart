import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

enum _SheetSortMode { recentOpened, lastModified, created, name }

class SheetsHomeScreen extends StatefulWidget {
  final AppState appState;
  final ValueChanged<int> onOpenSheet;
  final VoidCallback onCreateSheet;
  final ValueChanged<SavedLotSheet> onRenameSheet;
  final ValueChanged<SavedLotSheet> onDuplicateSheet;
  final ValueChanged<SavedLotSheet> onDeleteSheet;
  final void Function(BuildContext anchorCtx, SavedLotSheet sheet) onShareSheet;

  const SheetsHomeScreen({
    super.key,
    required this.appState,
    required this.onOpenSheet,
    required this.onCreateSheet,
    required this.onRenameSheet,
    required this.onDuplicateSheet,
    required this.onDeleteSheet,
    required this.onShareSheet,
  });

  @override
  State<SheetsHomeScreen> createState() => _SheetsHomeScreenState();
}

class _SheetsHomeScreenState extends State<SheetsHomeScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _SheetSortMode _sortMode = _SheetSortMode.recentOpened;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<MapEntry<int, SavedLotSheet>> _filteredAndSorted() {
    final q = _query.trim().toLowerCase();
    final entries = widget.appState.sheets
        .asMap()
        .entries
        .where((e) => q.isEmpty || e.value.name.toLowerCase().contains(q))
        .toList();

    entries.sort((a, b) {
      if (a.value.isPinned != b.value.isPinned) {
        return a.value.isPinned ? -1 : 1;
      }
      switch (_sortMode) {
        case _SheetSortMode.recentOpened:
          return b.value.lastOpenedAt.compareTo(a.value.lastOpenedAt);
        case _SheetSortMode.lastModified:
          return b.value.updatedAt.compareTo(a.value.updatedAt);
        case _SheetSortMode.created:
          return b.value.createdAt.compareTo(a.value.createdAt);
        case _SheetSortMode.name:
          return a.value.name
              .toLowerCase()
              .compareTo(b.value.name.toLowerCase());
      }
    });
    return entries;
  }

  void _showCombinedSummaryDialog(BuildContext context) {
    final state = widget.appState;
    final s = state.settings;
    final fs = s.fontSize;
    final sheets = state.sheets;
    final totalCts = sheets.fold(0.0, (sum, sh) => sum + sh.totalCts);
    final totalAmt = sheets.fold(0.0, (sum, sh) => sum + sh.totalAmt);
    final avgRate = totalCts == 0.0 ? 0.0 : (totalAmt / totalCts);

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Combined Summary (${sheets.length} Sheets)'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 30,
                dataRowMaxHeight: 34,
                columnSpacing: 14,
                horizontalMargin: 8,
                columns: [
                  DataColumn(
                      label: Text('Sheet',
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
                  ...sheets.map((sh) {
                    final avg =
                        sh.totalCts == 0.0 ? 0.0 : (sh.totalAmt / sh.totalCts);
                    final pct = totalCts == 0.0 ? 0.0 : (sh.totalCts / totalCts);
                    return DataRow(cells: [
                      DataCell(Text(sh.name,
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.w600))),
                      DataCell(Text(AppFormatters.formatCts(sh.totalCts, s),
                          style: TextStyle(fontSize: fs - 2))),
                      DataCell(Text(AppFormatters.formatRate(avg, s),
                          style: TextStyle(fontSize: fs - 2))),
                      DataCell(Text(AppFormatters.formatAmt(sh.totalAmt, s),
                          style: TextStyle(fontSize: fs - 2))),
                      DataCell(Text(AppFormatters.formatPercent(pct),
                          style: TextStyle(fontSize: fs - 2))),
                    ]);
                  }),
                  DataRow(
                    color: WidgetStatePropertyAll(Theme.of(ctx)
                        .colorScheme
                        .primaryContainer
                        .withValues(alpha: 0.35)),
                    cells: [
                      DataCell(Text('TOTAL',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(AppFormatters.formatCts(totalCts, s),
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(AppFormatters.formatRate(avgRate, s),
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(AppFormatters.formatAmt(totalAmt, s),
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                      DataCell(Text(totalCts == 0.0 ? '0.00%' : '100.00%',
                          style: TextStyle(
                              fontSize: fs - 2, fontWeight: FontWeight.bold))),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () async {
              final buf = StringBuffer();
              buf.writeln('*Diamond Lot Calc — Combined Summary (${sheets.length} Sheets)*');
              buf.writeln('─────────────────────');
              for (final sh in sheets) {
                final avg =
                    sh.totalCts == 0.0 ? 0.0 : (sh.totalAmt / sh.totalCts);
                final pct = totalCts == 0.0 ? 0.0 : (sh.totalCts / totalCts);
                buf.writeln(
                    '• ${sh.name}: ${AppFormatters.formatCts(sh.totalCts, s)} Cts | Avg ${AppFormatters.formatRate(avg, s)} | ${AppFormatters.formatAmt(sh.totalAmt, s)} (${AppFormatters.formatPercent(pct)})');
              }
              buf.writeln('─────────────────────');
              buf.writeln(
                  '*COMBINED TOTAL:* ${AppFormatters.formatCts(totalCts, s)} Cts | Avg ${AppFormatters.formatRate(avgRate, s)} | ${AppFormatters.formatAmt(totalAmt, s)}');
              await Clipboard.setData(ClipboardData(text: buf.toString()));
              if (ctx.mounted) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    content: Text('Combined summary copied!'),
                    duration: Duration(milliseconds: 1500),
                  ),
                );
              }
            },
            icon: const Icon(Icons.copy, size: 16),
            label: const Text('Copy'),
          ),
          Builder(
            builder: (btnCtx) => TextButton.icon(
              onPressed: () {
                final buf = StringBuffer();
                buf.writeln('*Diamond Lot Calc — Combined Summary (${sheets.length} Sheets)*');
                buf.writeln('─────────────────────');
                for (final sh in sheets) {
                  final avg =
                      sh.totalCts == 0.0 ? 0.0 : (sh.totalAmt / sh.totalCts);
                  final pct = totalCts == 0.0 ? 0.0 : (sh.totalCts / totalCts);
                  buf.writeln(
                      '• ${sh.name}: ${AppFormatters.formatCts(sh.totalCts, s)} Cts | Avg ${AppFormatters.formatRate(avg, s)} | ${AppFormatters.formatAmt(sh.totalAmt, s)} (${AppFormatters.formatPercent(pct)})');
                }
                buf.writeln('─────────────────────');
                buf.writeln(
                    '*COMBINED TOTAL:* ${AppFormatters.formatCts(totalCts, s)} Cts | Avg ${AppFormatters.formatRate(avgRate, s)} | ${AppFormatters.formatAmt(totalAmt, s)}');
                final box = btnCtx.findRenderObject() as RenderBox?;
                final origin = box != null
                    ? (box.localToGlobal(Offset.zero) & box.size)
                    : const Rect.fromLTWH(0, 0, 100, 100);
                SharePlus.instance.share(
                  ShareParams(
                    text: buf.toString(),
                    subject: 'Combined Diamond Lot Summary',
                    sharePositionOrigin: origin,
                  ),
                );
              },
              icon: const Icon(Icons.share, size: 16),
              label: const Text('Share'),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final s = state.settings;
    final fs = s.fontSize;
    final theme = Theme.of(context);
    final list = _filteredAndSorted();

    // Most recently opened sheet for the quick "Recent" banner
    SavedLotSheet? recentSheet;
    int recentIndex = 0;
    for (int i = 0; i < state.sheets.length; i++) {
      if (recentSheet == null ||
          state.sheets[i].lastOpenedAt.isAfter(recentSheet.lastOpenedAt)) {
        recentSheet = state.sheets[i];
        recentIndex = i;
      }
    }

    return Column(
      children: [
        // Top header with Search + Sort Chips
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
            border: Border(
              bottom: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      decoration: InputDecoration(
                        hintText: 'Search sheets...',
                        prefixIcon: const Icon(Icons.search, size: 20),
                        suffixIcon: _query.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.clear, size: 18),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  setState(() => _query = '');
                                },
                              )
                            : null,
                        isDense: true,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onChanged: (v) => setState(() => _query = v),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton.icon(
                    onPressed: widget.onCreateSheet,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('New'),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _SortChip(
                      label: 'Recent',
                      icon: Icons.access_time,
                      selected: _sortMode == _SheetSortMode.recentOpened,
                      onTap: () => setState(
                          () => _sortMode = _SheetSortMode.recentOpened),
                    ),
                    const SizedBox(width: 8),
                    _SortChip(
                      label: 'Last Changed',
                      icon: Icons.edit_calendar_outlined,
                      selected: _sortMode == _SheetSortMode.lastModified,
                      onTap: () => setState(
                          () => _sortMode = _SheetSortMode.lastModified),
                    ),
                    const SizedBox(width: 8),
                    _SortChip(
                      label: 'Created Date',
                      icon: Icons.calendar_today_outlined,
                      selected: _sortMode == _SheetSortMode.created,
                      onTap: () =>
                          setState(() => _sortMode = _SheetSortMode.created),
                    ),
                    const SizedBox(width: 8),
                    _SortChip(
                      label: 'Name (A-Z)',
                      icon: Icons.sort_by_alpha,
                      selected: _sortMode == _SheetSortMode.name,
                      onTap: () =>
                          setState(() => _sortMode = _SheetSortMode.name),
                    ),
                    if (state.sheets.length > 1) ...[
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(Icons.summarize_outlined, size: 16),
                        label: const Text('Combined Summary'),
                        onPressed: () => _showCombinedSummaryDialog(context),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        // All Sheets List (with Recent card inside scrollable list so compact screens don't clip)
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.search_off,
                          size: 40, color: theme.hintColor),
                      const SizedBox(height: 8),
                      Text(
                        'No matching sheets found.',
                        style: TextStyle(
                          fontSize: fs,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (_query.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _query = '');
                          },
                          icon: const Icon(Icons.clear, size: 16),
                          label: const Text('Clear Search'),
                        ),
                      ],
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
                  itemCount: list.length +
                      ((recentSheet != null && _query.isEmpty) ? 1 : 0),
                  itemBuilder: (ctx, rawIndex) {
                    final showRecent = recentSheet != null && _query.isEmpty;
                    if (showRecent && rawIndex == 0) {
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => widget.onOpenSheet(recentIndex),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  Icon(Icons.history,
                                      color: theme.colorScheme.primary,
                                      size: 22),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Recent: ${recentSheet.name}',
                                          style: TextStyle(
                                            fontSize: fs,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        Text(
                                          'Opened ${AppFormatters.formatShortDateTime(recentSheet.lastOpenedAt)} • ${AppFormatters.formatCts(recentSheet.totalCts, s)} Cts',
                                          style: TextStyle(
                                            fontSize:
                                                (fs - 2).clamp(10.0, 16.0),
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Icon(Icons.arrow_forward_ios, size: 15),
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                    final i = showRecent ? rawIndex - 1 : rawIndex;
                    final idx = list[i].key;
                    final sheet = list[i].value;
                    final isCurrent = idx == state.activeSheetIndex;
                    return Card(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isCurrent
                              ? theme.colorScheme.primary
                              : theme.colorScheme.outlineVariant,
                          width: isCurrent ? 1.5 : 1,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.onOpenSheet(idx),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.table_chart_outlined,
                                    color: theme.colorScheme.primary,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      sheet.name,
                                      style: TextStyle(
                                        fontSize: fs + 1,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  IconButton(
                                    icon: Icon(
                                      sheet.isPinned
                                          ? Icons.star
                                          : Icons.star_border,
                                      size: 20,
                                      color: sheet.isPinned
                                          ? Colors.amber.shade700
                                          : null,
                                    ),
                                    tooltip: sheet.isPinned ? 'Unpin' : 'Pin',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        state.togglePinSheet(sheet.id),
                                  ),
                                  Builder(
                                    builder: (btnCtx) => IconButton(
                                      icon: const Icon(Icons.share_outlined,
                                          size: 20),
                                      tooltip: 'Share / Export Sheet',
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () =>
                                          widget.onShareSheet(btnCtx, sheet),
                                    ),
                                  ),
                                  PopupMenuButton<String>(
                                    tooltip: 'Sheet Options',
                                    onSelected: (val) {
                                      if (val == 'open') {
                                        widget.onOpenSheet(idx);
                                      } else if (val == 'pin') {
                                        state.togglePinSheet(sheet.id);
                                      } else if (val == 'share') {
                                        widget.onShareSheet(ctx, sheet);
                                      } else if (val == 'rename') {
                                        widget.onRenameSheet(sheet);
                                      } else if (val == 'duplicate') {
                                        widget.onDuplicateSheet(sheet);
                                      } else if (val == 'delete') {
                                        widget.onDeleteSheet(sheet);
                                      }
                                    },
                                    itemBuilder: (_) => [
                                      const PopupMenuItem(
                                          value: 'open',
                                          child: Text('Open Sheet')),
                                      PopupMenuItem(
                                          value: 'pin',
                                          child: Text(sheet.isPinned
                                              ? 'Unpin Sheet'
                                              : 'Pin to Top')),
                                      const PopupMenuItem(
                                          value: 'share',
                                          child: Text('Share / Export (.xlsx)')),
                                      const PopupMenuItem(
                                          value: 'rename',
                                          child: Text('Rename')),
                                      const PopupMenuItem(
                                          value: 'duplicate',
                                          child: Text('Duplicate')),
                                      const PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Delete',
                                              style: TextStyle(
                                                  color: Colors.red))),
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '${AppFormatters.formatCts(sheet.totalCts, s)} Cts',
                                    style: TextStyle(
                                      fontSize: fs - 1,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  Text(
                                    AppFormatters.formatAmt(sheet.totalAmt, s),
                                    style: TextStyle(
                                      fontSize: fs - 1,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  Text(
                                    '${sheet.entryCount} entries • ${sheet.categories.length} tables',
                                    style: TextStyle(
                                      fontSize: fs - 2,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(height: 16),
                              Wrap(
                                spacing: 14,
                                runSpacing: 4,
                                children: [
                                  _MetaTag(
                                    icon: Icons.add_circle_outline,
                                    label:
                                        'Created: ${AppFormatters.formatShortDateTime(sheet.createdAt)}',
                                    fontSize: (fs - 3).clamp(10.0, 14.0),
                                  ),
                                  _MetaTag(
                                    icon: Icons.edit_outlined,
                                    label:
                                        'Changed: ${AppFormatters.formatShortDateTime(sheet.updatedAt)}',
                                    fontSize: (fs - 3).clamp(10.0, 14.0),
                                  ),
                                  _MetaTag(
                                    icon: Icons.visibility_outlined,
                                    label:
                                        'Opened: ${AppFormatters.formatShortDateTime(sheet.lastOpenedAt)}',
                                    fontSize: (fs - 3).clamp(10.0, 14.0),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _SortChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _SortChip({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      avatar: Icon(icon, size: 15),
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _MetaTag extends StatelessWidget {
  final IconData icon;
  final String label;
  final double fontSize;

  const _MetaTag({
    required this.icon,
    required this.label,
    required this.fontSize,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: fontSize + 2, color: color),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: fontSize, color: color)),
      ],
    );
  }
}

