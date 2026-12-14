import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

class EditLotDialog extends StatefulWidget {
  final String categoryName;
  final int rowSrNo;
  final String lotName;
  final SubLotData initialData;
  final AppSettings settings;
  final bool allowNegativeCts;
  final bool showSaveAndNext;

  const EditLotDialog({
    super.key,
    required this.categoryName,
    required this.rowSrNo,
    required this.lotName,
    required this.initialData,
    required this.settings,
    this.allowNegativeCts = false,
    this.showSaveAndNext = true,
  });

  @override
  State<EditLotDialog> createState() => _EditLotDialogState();
}

class _EditLotDialogState extends State<EditLotDialog> {
  late final TextEditingController _ctsCtrl;
  late final TextEditingController _rsCtrl;
  late final String _initialCtsText;
  late final String _initialRsText;

  double _previewCts = 0.0;
  double _previewRs = 0.0;
  String? _ctsError;
  String? _rsError;

  String _cleanNumText(double val, {int maxDecimals = 2}) {
    if (!val.isFinite || val.abs() > 1e15 || val == 0.0) return '';
    if ((val - val.roundToDouble()).abs() < 1e-6) {
      return val.round().toString();
    }
    return double.parse(val.toStringAsFixed(maxDecimals)).toString();
  }

  @override
  void initState() {
    super.initState();
    _previewCts = widget.initialData.cts;
    _previewRs = widget.initialData.effectiveRs;

    _initialCtsText = _cleanNumText(
      widget.initialData.cts,
      maxDecimals: widget.settings.ctsDecimals,
    );
    _initialRsText = _cleanNumText(_previewRs, maxDecimals: 2);

    _ctsCtrl = TextEditingController(text: _initialCtsText);
    _rsCtrl = TextEditingController(text: _initialRsText);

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
    super.dispose();
  }

  void _save({bool next = false}) {
    final cText = _ctsCtrl.text.trim();
    final rText = _rsCtrl.text.trim();
    if (cText == _initialCtsText && rText == _initialRsText) {
      FocusManager.instance.primaryFocus?.unfocus();
      Navigator.of(context).pop(next ? {'next': 1.0, 'unchanged': 1.0} : null);
      return;
    }
    final cts = cText.isEmpty ? 0.0 : double.tryParse(cText);
    final rs = rText.isEmpty ? 0.0 : double.tryParse(rText);

    String? cErr;
    String? rErr;
    if (cts == null || !cts.isFinite || cts.abs() > 1e9) {
      cErr = 'Enter valid Cts';
    } else if (!widget.allowNegativeCts && cts < 0) {
      cErr = 'Enter valid Cts (>= 0)';
    } else if (widget.allowNegativeCts && cts > 0) {
      cErr = 'Lot 4 (- Remove) must be 0 or negative';
    }
    if (rs == null || !rs.isFinite || rs < 0 || rs > 1e9) {
      rErr = 'Enter valid Rate (>= 0)';
    }
    if (cErr == null && rErr == null && cts == 0.0 && rs != 0.0) {
      cErr = 'Enter Cts or clear Rate';
    }
    if (cErr != null || rErr != null) {
      setState(() {
        _ctsError = cErr;
        _rsError = rErr;
      });
      return;
    }

    FocusManager.instance.primaryFocus?.unfocus();
    Navigator.of(context).pop({
      'cts': cts!,
      'rs': rs!,
      if (next) 'next': 1.0,
    });
  }

  Future<void> _confirmClear() async {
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
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      FocusManager.instance.primaryFocus?.unfocus();
      Navigator.of(context).pop({'cts': 0.0, 'rs': 0.0});
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final previewAmt = _previewCts * _previewRs;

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
              // Header with Clear button in top-right
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${widget.categoryName} • Row #${widget.rowSrNo}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.lotName,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: (widget.initialData.cts == 0.0 &&
                            widget.initialData.rs == 0.0 &&
                            widget.initialData.amt == 0.0)
                        ? null
                        : _confirmClear,
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('Clear', style: TextStyle(fontSize: 13)),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.red,
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _ctsCtrl,
                autofocus: true,
                keyboardType: TextInputType.numberWithOptions(
                  decimal: true,
                  signed: widget.allowNegativeCts,
                ),
                textInputAction: TextInputAction.next,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(
                    RegExp(
                      widget.allowNegativeCts
                          ? '^-?\\d*\\.?\\d{0,${widget.settings.ctsDecimals}}'
                          : '^\\d*\\.?\\d{0,${widget.settings.ctsDecimals}}',
                    ),
                  ),
                ],
                decoration: InputDecoration(
                  labelText: 'Carats (Cts)',
                  errorText: _ctsError,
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
                onSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color:
                      theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(10),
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
              const SizedBox(height: 16),
              // Clean horizontal button row
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        FocusManager.instance.primaryFocus?.unfocus();
                        Navigator.of(context).pop();
                      },
                      child: const Text('Cancel'),
                    ),
                  ),
                  if (widget.showSaveAndNext) ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.tonal(
                        onPressed: () => _save(next: true),
                        child: const Text('Save & Next'),
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _save,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Save'),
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
