import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

class HistoryScreen extends StatefulWidget {
  final AppState appState;
  const HistoryScreen({super.key, required this.appState});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  HistoryAction? _filterAction;
  bool _filterTableActions = false;
  String _dateFilter = 'All'; // 'All', 'Today', '7Days'
  String _searchQuery = '';
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _confirmUndo(HistoryEntry h) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Undo This Action?'),
        content: Text(
          'Revert ${h.lotLabel} in ${h.categoryName} (Row #${h.rowSrNo ?? '-'}) back to its previous value?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Undo'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      final ok = await widget.appState.undoHistoryEntry(h);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(ok
                ? 'Action undone successfully'
                : 'Could not undo (row or category no longer exists)'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final settings = state.settings;
    final fs = settings.fontSize;
    final theme = Theme.of(context);
    final now = DateTime.now();

    final filtered = state.history.where((h) {
      if (_filterTableActions) {
        final isTableAction = h.action == HistoryAction.rowAdd ||
            h.action == HistoryAction.rowDelete ||
            h.action == HistoryAction.categoryAdd ||
            h.action == HistoryAction.categoryDelete ||
            h.action == HistoryAction.categoryRename;
        if (!isTableAction) return false;
      } else if (_filterAction != null && h.action != _filterAction) {
        return false;
      }
      if (_dateFilter == 'Today') {
        final sameDay = h.timestamp.year == now.year &&
            h.timestamp.month == now.month &&
            h.timestamp.day == now.day;
        if (!sameDay) return false;
      } else if (_dateFilter == '7Days') {
        if (now.difference(h.timestamp) > const Duration(days: 7)) return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final text =
            '${h.categoryName} ${h.rowSrNo ?? ''} ${h.lotLabel} ${h.note} ${AppFormatters.formatDateTime(h.timestamp)}'
                .toLowerCase();
        if (!text.contains(q)) return false;
      }
      return true;
    }).toList();

    return Column(
      children: [
        // Search + Date Filter
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search size, row #, note, date...',
                    prefixIcon: const Icon(Icons.search, size: 18),
                    suffixIcon: _searchQuery.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _searchQuery = '');
                            },
                          ),
                    isDense: true,
                    border: const OutlineInputBorder(),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  ),
                  onChanged: (v) => setState(() => _searchQuery = v.trim()),
                ),
              ),
              const SizedBox(width: 8),
              DropdownButton<String>(
                value: _dateFilter,
                items: const [
                  DropdownMenuItem(value: 'All', child: Text('All Dates')),
                  DropdownMenuItem(value: 'Today', child: Text('Today')),
                  DropdownMenuItem(value: '7Days', child: Text('7 Days')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _dateFilter = v);
                },
              ),
            ],
          ),
        ),
        // Action Filter bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: theme.dividerColor)),
          ),
          child: Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: Text('All (${state.history.length})',
                            style: TextStyle(fontSize: fs - 1)),
                        selected:
                            _filterAction == null && !_filterTableActions,
                        onSelected: (_) => setState(() {
                          _filterAction = null;
                          _filterTableActions = false;
                        }),
                      ),
                      const SizedBox(width: 6),
                      _actionChip('Entry', HistoryAction.entry, fs),
                      const SizedBox(width: 6),
                      _actionChip('Update', HistoryAction.update, fs),
                      const SizedBox(width: 6),
                      _actionChip('Add (+)', HistoryAction.add, fs),
                      const SizedBox(width: 6),
                      _actionChip('Remove (-)', HistoryAction.remove, fs),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: Text('Table / Row',
                            style: TextStyle(fontSize: fs - 1)),
                        selected: _filterTableActions,
                        onSelected: (_) => setState(() {
                          _filterTableActions = !_filterTableActions;
                          if (_filterTableActions) _filterAction = null;
                        }),
                      ),
                      const SizedBox(width: 6),
                      _actionChip('Undo', HistoryAction.undo, fs),
                    ],
                  ),
                ),
              ),
              if (state.history.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_outlined),
                  tooltip: 'Clear History',
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Clear History?'),
                        content: const Text(
                            'This will delete all recorded history logs.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                                backgroundColor: Colors.red.shade700),
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Clear'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await state.clearHistory();
                    }
                  },
                ),
            ],
          ),
        ),
        // List
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No matching history records.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: fs, color: theme.hintColor),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(10),
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final h = filtered[idx];
                    final badgeColor = _badgeColor(h.action);
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: badgeColor.withValues(alpha: 0.15),
                          child: Icon(_badgeIcon(h.action),
                              color: badgeColor, size: 20),
                        ),
                        title: Text(
                          '${h.categoryName}${h.rowSrNo != null ? ' • Row #${h.rowSrNo}' : ''} • ${h.lotLabel}',
                          style: TextStyle(
                              fontSize: fs, fontWeight: FontWeight.w600),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (h.cts != 0 || h.amt != 0)
                              Text(
                                'Cts: ${AppFormatters.formatCts(h.cts, settings)}  |  Rate: ${AppFormatters.formatRate(h.rs, settings)}  |  Amt: ${AppFormatters.formatAmt(h.amt, settings)}',
                                style: TextStyle(
                                    fontSize: fs - 1,
                                    fontWeight: FontWeight.w500),
                              ),
                            if (h.note.isNotEmpty)
                              Text(h.note,
                                  style: TextStyle(
                                      fontSize: fs - 2,
                                      color: theme.hintColor)),
                            Text(
                              AppFormatters.formatDateTime(h.timestamp),
                              style: TextStyle(
                                  fontSize: fs - 2,
                                  color: theme.colorScheme.primary),
                            ),
                          ],
                        ),
                        trailing: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                h.isUndone ? 'UNDONE' : _badgeLabel(h.action),
                                style: TextStyle(
                                  fontSize: (fs - 3).clamp(10.0, 14.0),
                                  fontWeight: FontWeight.bold,
                                  color: h.isUndone
                                      ? theme.hintColor
                                      : badgeColor,
                                ),
                              ),
                            ),
                            if (h.canUndo) ...[
                              const SizedBox(height: 2),
                              InkWell(
                                onTap: () => _confirmUndo(h),
                                borderRadius: BorderRadius.circular(6),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 4, vertical: 1),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.undo,
                                          size: 13,
                                          color: theme.colorScheme.primary),
                                      const SizedBox(width: 2),
                                      Text(
                                        'Undo',
                                        style: TextStyle(
                                          fontSize: (fs - 3).clamp(10.0, 14.0),
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }

  Widget _actionChip(String label, HistoryAction action, double fs) {
    return FilterChip(
      label: Text(label, style: TextStyle(fontSize: fs - 1)),
      selected: !_filterTableActions && _filterAction == action,
      onSelected: (_) => setState(() {
        _filterTableActions = false;
        _filterAction = _filterAction == action ? null : action;
      }),
    );
  }

  Color _badgeColor(HistoryAction action) {
    switch (action) {
      case HistoryAction.add:
        return Colors.green.shade700;
      case HistoryAction.remove:
        return Colors.red.shade700;
      case HistoryAction.update:
        return Colors.orange.shade700;
      case HistoryAction.entry:
        return Colors.blue.shade700;
      case HistoryAction.rowAdd:
      case HistoryAction.categoryAdd:
      case HistoryAction.categoryRename:
        return Colors.teal.shade700;
      case HistoryAction.rowDelete:
      case HistoryAction.categoryDelete:
        return Colors.red.shade400;
      case HistoryAction.undo:
        return Colors.purple.shade700;
    }
  }

  IconData _badgeIcon(HistoryAction action) {
    switch (action) {
      case HistoryAction.add:
        return Icons.add_circle_outline;
      case HistoryAction.remove:
        return Icons.remove_circle_outline;
      case HistoryAction.update:
        return Icons.edit_outlined;
      case HistoryAction.entry:
        return Icons.input;
      case HistoryAction.rowAdd:
        return Icons.playlist_add;
      case HistoryAction.categoryAdd:
        return Icons.create_new_folder_outlined;
      case HistoryAction.categoryRename:
        return Icons.drive_file_rename_outline;
      case HistoryAction.rowDelete:
      case HistoryAction.categoryDelete:
        return Icons.delete_outline;
      case HistoryAction.undo:
        return Icons.undo;
    }
  }

  String _badgeLabel(HistoryAction action) {
    switch (action) {
      case HistoryAction.add:
        return 'ADD +';
      case HistoryAction.remove:
        return 'REMOVE -';
      case HistoryAction.update:
        return 'UPDATED';
      case HistoryAction.entry:
        return 'ENTRY';
      case HistoryAction.rowAdd:
        return 'ROW +';
      case HistoryAction.rowDelete:
        return 'ROW -';
      case HistoryAction.categoryDelete:
        return 'SIZE -';
      case HistoryAction.categoryAdd:
        return 'SIZE +';
      case HistoryAction.categoryRename:
        return 'RENAME';
      case HistoryAction.undo:
        return 'UNDO';
    }
  }
}
