import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../state/app_state.dart';
import '../utils/formatters.dart';

class BinScreen extends StatefulWidget {
  final AppState appState;
  const BinScreen({super.key, required this.appState});

  @override
  State<BinScreen> createState() => _BinScreenState();
}

class _BinScreenState extends State<BinScreen> {
  BinItemType? _filterType;

  Future<void> _restoreItem(BinItem item) async {
    final err = await widget.appState.restoreBinItem(item);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), duration: const Duration(seconds: 3)),
      );
      return;
    }
    final target = switch (item.type) {
      BinItemType.row => '${item.sheetName} • ${item.categoryName ?? ''}',
      BinItemType.category => '${item.sheetName} (${item.categoryName ?? ''})',
      BinItemType.sheet => item.sheetName,
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Restored to $target'),
        duration: const Duration(milliseconds: 1500),
      ),
    );
  }

  Future<void> _confirmDeleteForever(BinItem item) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Permanently?'),
        content: Text(
          'This ${item.type.name} (${item.summary.isNotEmpty ? item.summary : item.sheetName}) will be permanently removed and cannot be restored.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.appState.deleteBinItemPermanently(item.id);
    }
  }

  Future<void> _confirmEmptyBin() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Empty Recycle Bin?'),
        content: Text(
          'Permanently delete all ${widget.appState.bin.length} item(s) in the Bin? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Empty Bin'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await widget.appState.emptyBin();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.appState;
    final fs = state.settings.fontSize;
    final theme = Theme.of(context);
    final items = state.bin
        .where((b) => _filterType == null || b.type == _filterType)
        .toList();

    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerLow,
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
                        label: Text('All (${state.bin.length})',
                            style: TextStyle(fontSize: fs - 1)),
                        selected: _filterType == null,
                        onSelected: (_) => setState(() => _filterType = null),
                      ),
                      const SizedBox(width: 6),
                      _typeChip('Rows', BinItemType.row, fs),
                      const SizedBox(width: 6),
                      _typeChip('Tables', BinItemType.category, fs),
                      const SizedBox(width: 6),
                      _typeChip('Sheets', BinItemType.sheet, fs),
                    ],
                  ),
                ),
              ),
              if (state.bin.isNotEmpty)
                IconButton(
                  icon: const Icon(Icons.delete_sweep_outlined,
                      color: Colors.red),
                  tooltip: 'Empty Bin',
                  onPressed: _confirmEmptyBin,
                ),
            ],
          ),
        ),
        Expanded(
          child: items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.delete_outline,
                            size: 48, color: theme.hintColor),
                        const SizedBox(height: 10),
                        Text(
                          state.bin.isEmpty
                              ? 'Recycle Bin is Empty'
                              : 'No matching items in Bin',
                          style: TextStyle(
                            fontSize: fs + 1,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Deleted rows, size tables, and sheets appear here so you can restore them back to their exact original place.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: (fs - 2).clamp(11.0, 15.0),
                            color: theme.hintColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    final (label, color, icon) = switch (item.type) {
                      BinItemType.row => (
                          'ROW',
                          Colors.blue.shade700,
                          Icons.table_rows_outlined
                        ),
                      BinItemType.category => (
                          'TABLE',
                          Colors.orange.shade700,
                          Icons.view_module_outlined
                        ),
                      BinItemType.sheet => (
                          'SHEET',
                          Colors.purple.shade700,
                          Icons.description_outlined
                        ),
                    };
                    final originText = switch (item.type) {
                      BinItemType.row =>
                        'From: ${item.sheetName}  ›  ${item.categoryName ?? ''}',
                      BinItemType.category =>
                        'From: ${item.sheetName}  ›  Table "${item.categoryName ?? ''}"',
                      BinItemType.sheet => 'Sheet: ${item.sheetName}',
                    };

                    return Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor:
                                      color.withValues(alpha: 0.14),
                                  child: Icon(icon, size: 18, color: color),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        originText,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: fs,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      if (item.summary.isNotEmpty)
                                        Text(
                                          item.summary,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: fs - 2,
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: (fs - 3).clamp(10.0, 14.0),
                                      fontWeight: FontWeight.bold,
                                      color: color,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Deleted: ${AppFormatters.formatShortDateTime(item.deletedAt)}',
                                    style: TextStyle(
                                      fontSize: (fs - 2).clamp(10.0, 14.0),
                                      color: theme.hintColor,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_forever_outlined,
                                    size: 20,
                                    color: Colors.red,
                                  ),
                                  tooltip: 'Delete Forever',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _confirmDeleteForever(item),
                                ),
                                const SizedBox(width: 4),
                                FilledButton.tonalIcon(
                                  onPressed: () => _restoreItem(item),
                                  icon: const Icon(Icons.restore, size: 16),
                                  label: const Text('Restore'),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                ),
                              ],
                            ),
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

  Widget _typeChip(String label, BinItemType type, double fs) {
    return FilterChip(
      label: Text(label, style: TextStyle(fontSize: fs - 1)),
      selected: _filterType == type,
      onSelected: (_) =>
          setState(() => _filterType = _filterType == type ? null : type),
    );
  }
}

