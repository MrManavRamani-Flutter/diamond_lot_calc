import 'package:material_ui/material_ui.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

/// Clean Excel cell for Lot 3 (+ Add) and Lot 4 (- Remove).
/// Dynamically sizes its Cts, Rate, and Amt sub-columns so no number is ellipsized.
class ActionLotCell extends StatelessWidget {
  final SubLotData lot;
  final AppSettings settings;
  final bool isRemove; // false = Lot 3 (+ Add), true = Lot 4 (- Remove)
  final double width;
  final double ctsW;
  final double rsW;
  final double amtW;
  final double zoomScale;
  final VoidCallback onActionTap;
  final VoidCallback onDirectEdit;

  const ActionLotCell({
    super.key,
    required this.lot,
    required this.settings,
    required this.isRemove,
    required this.width,
    required this.ctsW,
    required this.rsW,
    required this.amtW,
    this.zoomScale = 1.0,
    required this.onActionTap,
    required this.onDirectEdit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accentColor =
        isRemove ? Colors.red.shade700 : Colors.green.shade700;
    final bgTint = isRemove
        ? Colors.red.withValues(alpha: 0.05)
        : Colors.green.withValues(alpha: 0.05);
    final fs = settings.fontSize * zoomScale;
    final hasValue =
        lot.cts.abs() > 1e-9 || lot.rs.abs() > 1e-9 || lot.amt.abs() > 1e-9;

    return Container(
      width: width,
      padding: EdgeInsets.symmetric(
        horizontal: 6 * zoomScale,
        vertical: 3 * zoomScale,
      ),
      decoration: BoxDecoration(
        color: bgTint,
        border: Border(
          right: BorderSide(color: theme.dividerColor, width: 1),
        ),
      ),
      child: Row(
        children: [
          // Accumulated values (tap to manually edit/clear if non-zero)
          Expanded(
            child: InkWell(
              onTap: hasValue ? onDirectEdit : onActionTap,
              borderRadius: BorderRadius.circular(4),
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 2 * zoomScale),
                child: Row(
                  children: [
                    SizedBox(
                      width: ctsW,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          hasValue
                              ? AppFormatters.formatCts(lot.cts, settings)
                              : '-',
                          textAlign: TextAlign.right,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: fs - (1 * zoomScale),
                            fontWeight: FontWeight.w600,
                            color: hasValue ? accentColor : theme.hintColor,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 6 * zoomScale),
                    SizedBox(
                      width: rsW,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          hasValue
                              ? AppFormatters.formatRate(
                                  lot.effectiveRs, settings)
                              : '-',
                          textAlign: TextAlign.right,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: fs - (2 * zoomScale),
                            color: theme.textTheme.bodySmall?.color,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 6 * zoomScale),
                    SizedBox(
                      width: amtW,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          hasValue
                              ? AppFormatters.formatAmt(lot.amt, settings)
                              : '-',
                          textAlign: TextAlign.right,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: fs - (1 * zoomScale),
                            fontWeight: FontWeight.w700,
                            color: hasValue ? accentColor : theme.hintColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SizedBox(width: 6 * zoomScale),
          // Clear +Add / -Remove pill button
          Material(
            color: accentColor,
            borderRadius: BorderRadius.circular(4 * zoomScale),
            child: InkWell(
              onTap: onActionTap,
              borderRadius: BorderRadius.circular(4 * zoomScale),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 7 * zoomScale,
                  vertical: 3 * zoomScale,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isRemove ? Icons.remove : Icons.add,
                      size: 13 * zoomScale,
                      color: Colors.white,
                    ),
                    SizedBox(width: 2 * zoomScale),
                    Text(
                      isRemove ? 'Remove' : 'Add',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11 * zoomScale,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
