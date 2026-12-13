import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

class EditLotDialog extends StatefulWidget {
  final String categoryName;
  final int rowSrNo;
  final String lotName;
  final SubLotData initialData;
  final AppSettings settings;
  final bool allowNegativeCts;

  const EditLotDialog({
    super.key,
    required this.categoryName,
    required this.rowSrNo,
    required this.lotName,
    required this.initialData,
    required this.settings,
    this.allowNegativeCts = false,
  });

  @override
  State<EditLotDialog> createState() => _EditLotDialogState();
}

class _EditLotDialogState extends State<EditLotDialog> {
  late final TextEditingController _ctsCtrl;
  late final TextEditingController _rsCtrl;

  double _previewCts = 0.0;
  double _previewRs = 0.0;

  @override
  void initState() {
    super.initState();
    _previewCts = widget.initialData.cts;
    _previewRs = widget.initialData.effectiveRs;

    _ctsCtrl = TextEditingController(
      text: widget.initialData.cts == 0.0
          ? ''
          : widget.initialData.cts.toString(),
    );
    _rsCtrl = TextEditingController(
      text: _previewRs == 0.0 ? '' : _previewRs.toString(),
    );

    _ctsCtrl.addListener(_updatePreview);
    _rsCtrl.addListener(_updatePreview);
  }

  void _updatePreview() {
    setState(() {
      _previewCts = double.tryParse(_ctsCtrl.text.trim()) ?? 0.0;
      _previewRs = double.tryParse(_rsCtrl.text.trim()) ?? 0.0;
    });
  }

  @override
  void dispose() {
    _ctsCtrl.dispose();
    _rsCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final previewAmt = _previewCts * _previewRs;
    final regex = widget.allowNegativeCts
        ? RegExp(r'^-?\d*\.?\d*')
        : RegExp(r'^\d*\.?\d*');

    return AlertDialog(
      title: Text(
        '${widget.categoryName} • Row #${widget.rowSrNo}\n${widget.lotName}',
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _ctsCtrl,
            autofocus: true,
            keyboardType: TextInputType.numberWithOptions(
              decimal: true,
              signed: widget.allowNegativeCts,
            ),
            textInputAction: TextInputAction.next,
            onTapOutside: (_) =>
                FocusManager.instance.primaryFocus?.unfocus(),
            inputFormatters: [FilteringTextInputFormatter.allow(regex)],
            decoration: const InputDecoration(
              labelText: 'Carats (Cts)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _rsCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.done,
            onTapOutside: (_) =>
                FocusManager.instance.primaryFocus?.unfocus(),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
            ],
            decoration: InputDecoration(
              labelText: 'Rate (${widget.settings.currencySymbol} / Ct)',
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _save(),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('Calculated Amt:',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                Text(
                  AppFormatters.formatAmt(previewAmt, widget.settings),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final confirm = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Clear Lot Data?'),
                content: Text(
                    'Are you sure you want to clear ${widget.lotName} in Row #${widget.rowSrNo}?'),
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
            if (confirm == true && context.mounted) {
              Navigator.of(context).pop({'cts': 0.0, 'rs': 0.0});
            }
          },
          child: const Text('Clear (0)', style: TextStyle(color: Colors.red)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _save,
          icon: const Icon(Icons.check, size: 18),
          label: const Text('Save / Update'),
        ),
      ],
    );
  }

  void _save() {
    final cts = double.tryParse(_ctsCtrl.text.trim()) ?? 0.0;
    final rs = double.tryParse(_rsCtrl.text.trim()) ?? 0.0;
    Navigator.of(context).pop({'cts': cts, 'rs': rs});
  }
}

