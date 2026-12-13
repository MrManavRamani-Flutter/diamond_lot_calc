import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

class LotActionDialog extends StatefulWidget {
  final String categoryName;
  final int rowSrNo;
  final String lotName;
  final SubLotData currentLot;
  final AppSettings settings;
  final bool isRemove;
  final Future<void> Function(double cts, double rs) onApply;

  const LotActionDialog({
    super.key,
    required this.categoryName,
    required this.rowSrNo,
    required this.lotName,
    required this.currentLot,
    required this.settings,
    required this.isRemove,
    required this.onApply,
  });

  @override
  State<LotActionDialog> createState() => _LotActionDialogState();
}

class _LotActionDialogState extends State<LotActionDialog> {
  final _ctsCtrl = TextEditingController();
  final _rsCtrl = TextEditingController();
  final _ctsFocus = FocusNode();

  double _previewCts = 0.0;
  double _previewRs = 0.0;
  double _currentCts = 0.0;
  double _currentAmt = 0.0;

  @override
  void initState() {
    super.initState();
    _currentCts = widget.currentLot.cts;
    _currentAmt = widget.currentLot.amt;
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
    _ctsFocus.dispose();
    super.dispose();
  }

  Future<void> _submit({required bool closeAfter}) async {
    final cts = double.tryParse(_ctsCtrl.text.trim()) ?? 0.0;
    final rs = double.tryParse(_rsCtrl.text.trim()) ?? 0.0;
    if (cts <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter valid Cts (> 0)'),
          duration: Duration(seconds: 1),
        ),
      );
      return;
    }

    if (widget.isRemove) {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Confirm Remove'),
          content: Text(
            'Remove ${AppFormatters.formatCts(cts, widget.settings)} Cts @ ${AppFormatters.formatRate(rs, widget.settings)} (${AppFormatters.formatAmt(cts * rs, widget.settings)}) from ${widget.categoryName} • Row #${widget.rowSrNo}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirm Remove'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
    }

    await widget.onApply(cts, rs);

    if (!mounted) return;
    if (closeAfter) {
      Navigator.of(context).pop();
    } else {
      setState(() {
        if (widget.isRemove) {
          _currentCts -= cts;
          _currentAmt -= (cts * rs);
        } else {
          _currentCts += cts;
          _currentAmt += (cts * rs);
        }
        _ctsCtrl.clear();
        _rsCtrl.clear();
      });
      _ctsFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        widget.isRemove ? Colors.red.shade700 : Colors.green.shade700;
    final previewAmt = _previewCts * _previewRs;

    return AlertDialog(
      title: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: accent,
            child: Icon(
              widget.isRemove ? Icons.remove : Icons.add,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${widget.categoryName} • Row #${widget.rowSrNo}\n${widget.lotName}',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withValues(alpha: 0.3)),
              ),
              child: Text(
                'Current: ${AppFormatters.formatCts(_currentCts, widget.settings)} Cts  |  ${AppFormatters.formatAmt(_currentAmt, widget.settings)}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: accent,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctsCtrl,
              focusNode: _ctsFocus,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: InputDecoration(
                labelText: widget.isRemove ? 'Remove Carats (-Cts)' : 'Add Carats (+Cts)',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rsCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
              ],
              decoration: InputDecoration(
                labelText: 'Rate (${widget.settings.currencySymbol} / Ct)',
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) => _submit(closeAfter: true),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest
                    .withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    widget.isRemove ? 'Remove Amt:' : 'Add Amt:',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Text(
                    AppFormatters.formatAmt(previewAmt, widget.settings),
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                      color: accent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        OutlinedButton(
          onPressed: () => _submit(closeAfter: false),
          child: Text(widget.isRemove ? 'Remove & Next' : 'Add & Next'),
        ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: accent),
          onPressed: () => _submit(closeAfter: true),
          icon: const Icon(Icons.check, size: 18),
          label: Text(widget.isRemove ? 'Remove' : 'Add'),
        ),
      ],
    );
  }
}

