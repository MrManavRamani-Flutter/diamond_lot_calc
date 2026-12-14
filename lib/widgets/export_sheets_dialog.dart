import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';

/// Multi-sheet selection dialog used when exporting when more than 1 sheet exists.
class ExportSheetsDialog extends StatefulWidget {
  final List<SavedLotSheet> sheets;
  final String initialSelectedId;
  final String title;
  final String confirmLabel;
  final IconData confirmIcon;

  const ExportSheetsDialog({
    super.key,
    required this.sheets,
    required this.initialSelectedId,
    this.title = 'Select Sheets to Export',
    this.confirmLabel = 'Export',
    this.confirmIcon = Icons.file_download_outlined,
  });

  static Future<List<SavedLotSheet>?> show(
    BuildContext context, {
    required List<SavedLotSheet> sheets,
    required String initialSelectedId,
    String title = 'Select Sheets to Export',
    String confirmLabel = 'Export',
    IconData confirmIcon = Icons.file_download_outlined,
  }) {
    return showDialog<List<SavedLotSheet>>(
      context: context,
      builder: (_) => ExportSheetsDialog(
        sheets: sheets,
        initialSelectedId: initialSelectedId,
        title: title,
        confirmLabel: confirmLabel,
        confirmIcon: confirmIcon,
      ),
    );
  }

  @override
  State<ExportSheetsDialog> createState() => _ExportSheetsDialogState();
}

class _ExportSheetsDialogState extends State<ExportSheetsDialog> {
  late final Set<String> _selectedIds;

  @override
  void initState() {
    super.initState();
    _selectedIds = {widget.initialSelectedId};
  }

  @override
  Widget build(BuildContext context) {
    final sheets = widget.sheets;
    final allSelected = _selectedIds.length == sheets.length;

    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 360,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${_selectedIds.length} of ${sheets.length} selected',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  TextButton(
                    onPressed: () {
                      setState(() {
                        if (allSelected) {
                          _selectedIds.clear();
                        } else {
                          _selectedIds.addAll(sheets.map((s) => s.id));
                        }
                      });
                    },
                    child: Text(allSelected ? 'Clear All' : 'Select All'),
                  ),
                ],
              ),
              const Divider(height: 1),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 260),
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: sheets.length,
                  itemBuilder: (_, i) {
                    final s = sheets[i];
                    final checked = _selectedIds.contains(s.id);
                    return CheckboxListTile(
                      value: checked,
                      dense: true,
                      controlAffinity: ListTileControlAffinity.leading,
                      title: Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text('${s.entryCount} entries'),
                      onChanged: (v) {
                        setState(() {
                          if (v == true) {
                            _selectedIds.add(s.id);
                          } else {
                            _selectedIds.remove(s.id);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _selectedIds.isEmpty
              ? null
              : () {
                  final picked =
                      sheets.where((s) => _selectedIds.contains(s.id)).toList();
                  Navigator.of(context).pop(picked);
                },
          icon: Icon(widget.confirmIcon, size: 18),
          label: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

