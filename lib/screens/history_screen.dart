import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final settings = state.settings;
    final fs = settings.fontSize;
    final theme = Theme.of(context);

    final filtered = _filterAction == null
        ? state.history
        : state.history.where((h) => h.action == _filterAction).toList();

    return Column(
      children: [
        // Filter bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
                        selected: _filterAction == null,
                        onSelected: (_) => setState(() => _filterAction = null),
                      ),
                      const SizedBox(width: 6),
                      _actionChip('Entry', HistoryAction.entry, fs),
                      const SizedBox(width: 6),
                      _actionChip('Update', HistoryAction.update, fs),
                      const SizedBox(width: 6),
                      _actionChip('Add (+)', HistoryAction.add, fs),
                      const SizedBox(width: 6),
                      _actionChip('Remove (-)', HistoryAction.remove, fs),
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
                    'No history records yet.\nAdd or update any lot to see date-wise logs here.',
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
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: badgeColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _badgeLabel(h.action),
                            style: TextStyle(
                              fontSize: fs - 2,
                              fontWeight: FontWeight.bold,
                              color: badgeColor,
                            ),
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

  Widget _actionChip(String label, HistoryAction action, double fs) {
    return FilterChip(
      label: Text(label, style: TextStyle(fontSize: fs - 1)),
      selected: _filterAction == action,
      onSelected: (_) => setState(
        () => _filterAction = _filterAction == action ? null : action,
      ),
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
        return Colors.teal.shade700;
      case HistoryAction.rowDelete:
        return Colors.red.shade400;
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
      case HistoryAction.rowDelete:
        return Icons.delete_outline;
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
      case HistoryAction.categoryAdd:
        return 'SIZE +';
    }
  }
}
