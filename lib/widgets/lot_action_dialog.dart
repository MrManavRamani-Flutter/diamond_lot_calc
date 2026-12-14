import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

class LotActionDialog extends StatefulWidget {
  final String categoryName;
  final int rowSrNo;
  final String lotName;
  final SubLotData currentLot;
  final double rowTotalCts;
  final AppSettings settings;
  final bool isRemove;
  final Future<void> Function(double cts, double rs) onApply;

  const LotActionDialog({
    super.key,
    required this.categoryName,
    required this.rowSrNo,
    required this.lotName,
    required this.currentLot,
    required this.rowTotalCts,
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
  double _availableRowCts = 0.0;
  String? _ctsError;
  String? _rsError;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _currentCts = widget.currentLot.cts;
    _currentAmt = widget.currentLot.amt;
    _availableRowCts = widget.rowTotalCts;
    _ctsCtrl.addListener(_updatePreview);
    _rsCtrl.addListener(_updatePreview);
  }

  void _updatePreview() {
    setState(() {
      _previewCts = double.tryParse(_ctsCtrl.text.trim()) ?? 0.0;
      _previewRs = double.tryParse(_rsCtrl.text.trim()) ?? 0.0;
      _ctsError = null;
      _rsError = null;
    });
  }

  @override
  void dispose() {
    _ctsCtrl.dispose();
    _rsCtrl.dispose();
    _ctsFocus.dispose();
    super.dispose();
  }

  bool _validate() {
    final ctsText = _ctsCtrl.text.trim();
    final rsText = _rsCtrl.text.trim();
    final cts = double.tryParse(ctsText);
    final rs = rsText.isEmpty ? 0.0 : double.tryParse(rsText);

    String? cErr;
    String? rErr;
    if (cts == null || !cts.isFinite || cts <= 0 || cts > 1e9) {
      cErr = 'Enter valid Cts (> 0)';
    }
    if (rs == null || !rs.isFinite || rs < 0 || rs > 1e9) {
      rErr = 'Enter valid Rate (>= 0)';
    }
    if (cErr == null && rErr == null && !(cts! * rs!).isFinite) {
      cErr = 'Amount too large';
    }
    if (cErr != null || rErr != null) {
      setState(() {
        _ctsError = cErr;
        _rsError = rErr;
      });
      return false;
    }
    return true;
  }

  Future<void> _submit({required bool closeAfter}) async {
    if (_isSubmitting || !_validate()) return;
    setState(() => _isSubmitting = true);
    try {
      final cts = double.parse(_ctsCtrl.text.trim());
      final rs = _rsCtrl.text.trim().isEmpty
          ? 0.0
          : double.parse(_rsCtrl.text.trim());
      final exceedsAvailable = widget.isRemove && cts > _availableRowCts;

      if (widget.isRemove) {
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Confirm Remove'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Remove ${AppFormatters.formatCts(cts, widget.settings)} Cts @ ${AppFormatters.formatRate(rs, widget.settings)} (${AppFormatters.formatAmt(cts * rs, widget.settings)}) from ${widget.categoryName} • Row #${widget.rowSrNo}?',
                ),
                if (exceedsAvailable) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.red.shade400),
                    ),
                    child: Text(
                      'Warning: Removing more than available row total (${AppFormatters.formatCts(_availableRowCts, widget.settings)} Cts). Row total will become negative.',
                      style: TextStyle(
                        color: Colors.red.shade800,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ],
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
        FocusManager.instance.primaryFocus?.unfocus();
        Navigator.of(context).pop();
      } else {
        setState(() {
          if (widget.isRemove) {
            _currentCts -= cts;
            _currentAmt -= (cts * rs);
            _availableRowCts -= cts;
          } else {
            _currentCts += cts;
            _currentAmt += (cts * rs);
            _availableRowCts += cts;
          }
        });
        _ctsCtrl.clear();
        _rsCtrl.clear();
        _ctsFocus.requestFocus();
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent =
        widget.isRemove ? Colors.red.shade700 : Colors.green.shade700;
    final previewAmt = _previewCts * _previewRs;
    final exceedsAvailable =
        widget.isRemove && _previewCts > _availableRowCts;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Compact Header with Close (X) button
              Row(
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor: accent,
                    child: Icon(
                      widget.isRemove ? Icons.remove : Icons.add,
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.categoryName} • Row #${widget.rowSrNo}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: accent,
                          ),
                        ),
                        Text(
                          widget.lotName,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: 'Close',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: accent.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lot Total: ${AppFormatters.formatCts(_currentCts, widget.settings)} Cts  |  ${AppFormatters.formatAmt(_currentAmt, widget.settings)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: accent,
                        fontSize: 13,
                      ),
                    ),
                    if (widget.isRemove)
                      Text(
                        'Available Row Total: ${AppFormatters.formatCts(_availableRowCts, widget.settings)} Cts',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.hintColor,
                        ),
                      ),
                  ],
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
                  FilteringTextInputFormatter.allow(
                    RegExp('^\\d*\\.?\\d{0,${widget.settings.ctsDecimals}}'),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: widget.isRemove
                      ? 'Remove Carats (-Cts)'
                      : 'Add Carats (+Cts)',
                  errorText: _ctsError,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (exceedsAvailable) ...[
                const SizedBox(height: 6),
                Text(
                  '⚠ Removing more than available Cts (${AppFormatters.formatCts(_availableRowCts, widget.settings)} Cts)',
                  style: TextStyle(
                    color: Colors.red.shade700,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _rsCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                textInputAction: TextInputAction.done,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(
                      widget.settings.rateDecimals == 0
                          ? r'^\d*'
                          : '^\\d*\\.?\\d{0,${widget.settings.rateDecimals}}',
                    ),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: 'Rate (${widget.settings.currencySymbol} / Ct)',
                  errorText: _rsError,
                  border: const OutlineInputBorder(),
                ),
                onSubmitted: (_) => _submit(closeAfter: true),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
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
              const SizedBox(height: 16),
              // Clean horizontal button row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed:
                          _isSubmitting ? null : () => _submit(closeAfter: false),
                      child:
                          Text(widget.isRemove ? 'Remove & Next' : 'Add & Next'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      onPressed:
                          _isSubmitting ? null : () => _submit(closeAfter: true),
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(widget.isRemove ? 'Remove' : 'Add'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
