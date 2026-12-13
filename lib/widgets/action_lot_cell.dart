import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

/// Inline + Add (Lot 3) or - Remove (Lot 4) cell with ✓ button.
/// Clears input fields immediately upon clicking ✓ and updates accumulated Amount.
class ActionLotCell extends StatefulWidget {
  final SubLotData lot;
  final AppSettings settings;
  final bool isRemove; // false = Lot 3 (+ Add), true = Lot 4 (- Remove)
  final double width;
  final void Function(double cts, double rs) onApply;
  final VoidCallback onDirectEdit;

  const ActionLotCell({
    super.key,
    required this.lot,
    required this.settings,
    required this.isRemove,
    required this.width,
    required this.onApply,
    required this.onDirectEdit,
  });

  @override
  State<ActionLotCell> createState() => _ActionLotCellState();
}

class _ActionLotCellState extends State<ActionLotCell> {
  final _ctsCtrl = TextEditingController();
  final _rsCtrl = TextEditingController();
  final _ctsFocus = FocusNode();

  @override
  void dispose() {
    _ctsCtrl.dispose();
    _rsCtrl.dispose();
    _ctsFocus.dispose();
    super.dispose();
  }

  void _submit() {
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

    widget.onApply(cts, rs);

    // Clear fields immediately after applying and close keyboard
    _ctsCtrl.clear();
    _rsCtrl.clear();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor =
        widget.isRemove ? Colors.red.shade700 : Colors.green.shade700;
    final bgTint = widget.isRemove
        ? Colors.red.withValues(alpha: 0.05)
        : Colors.green.withValues(alpha: 0.05);
    final fs = widget.settings.fontSize;

    final hasValue = widget.lot.cts != 0.0 || widget.lot.amt != 0.0;

    return Container(
      width: widget.width,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      decoration: BoxDecoration(
        color: bgTint,
        border: Border(
          right: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top: Current accumulated values (tap to manually edit/reset)
          InkWell(
            onTap: widget.onDirectEdit,
            borderRadius: BorderRadius.circular(3),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Text(
                      hasValue
                          ? AppFormatters.formatCts(
                              widget.lot.cts, widget.settings)
                          : '0.00',
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: fs - 1,
                        fontWeight: FontWeight.w600,
                        color: hasValue ? accentColor : theme.hintColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    flex: 3,
                    child: Text(
                      hasValue
                          ? AppFormatters.formatRate(
                              widget.lot.effectiveRs, widget.settings)
                          : '-',
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: fs - 2,
                        color: theme.textTheme.bodySmall?.color,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    flex: 4,
                    child: Text(
                      hasValue
                          ? AppFormatters.formatAmt(
                              widget.lot.amt, widget.settings)
                          : '-',
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: fs - 1,
                        fontWeight: FontWeight.w700,
                        color: hasValue ? accentColor : theme.hintColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 3),
          // Bottom: Inline Cts + Rs + ✓ (Right) button
          Row(
            children: [
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: _ctsCtrl,
                    focusNode: _ctsFocus,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    style: TextStyle(fontSize: fs - 1),
                    decoration: InputDecoration(
                      hintText: widget.isRemove ? '-Cts' : '+Cts',
                      hintStyle: TextStyle(fontSize: fs - 2),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 8),
                      border: const OutlineInputBorder(),
                      filled: true,
                      fillColor: theme.colorScheme.surface,
                    ),
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    onSubmitted: (_) => FocusScope.of(context).nextFocus(),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                flex: 4,
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: _rsCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    textInputAction: TextInputAction.done,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                    ],
                    style: TextStyle(fontSize: fs - 1),
                    decoration: InputDecoration(
                      hintText: widget.settings.currencySymbol,
                      hintStyle: TextStyle(fontSize: fs - 2),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 8),
                      border: const OutlineInputBorder(),
                      filled: true,
                      fillColor: theme.colorScheme.surface,
                    ),
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              SizedBox(
                width: 34,
                height: 36,
                child: Tooltip(
                  message: widget.isRemove ? 'Remove (-)' : 'Add (+)',
                  child: Material(
                    color: accentColor,
                    borderRadius: BorderRadius.circular(4),
                    child: InkWell(
                      onTap: _submit,
                      borderRadius: BorderRadius.circular(4),
                      child: const Icon(
                        Icons.check,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
