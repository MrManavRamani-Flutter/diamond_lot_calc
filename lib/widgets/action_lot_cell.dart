import 'package:flutter/material.dart';
import '../models/lot_models.dart';
import '../utils/formatters.dart';

/// Clean Excel cell for Lot 3 (+ Add) and Lot 4 (- Remove).
/// Shows current accumulated Cts | Avg Rate | Amt, plus a clear +Add / -Remove button
/// so the user always knows exactly where to tap, and scales cleanly with zoomScale.
class ActionLotCell extends StatelessWidget {
  final SubLotData lot;
  final AppSettings settings;
  final bool isRemove; // false = Lot 3 (+ Add), true = Lot 4 (- Remove)
  final double width;
  final double zoomScale;
  final VoidCallback onActionTap;
  final VoidCallback onDirectEdit;

  const ActionLotCell({
    super.key,
    required this.lot,
    required this.settings,
    required this.isRemove,
    required this.width,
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
    final hasValue = lot.cts != 0.0 || lot.amt != 0.0;

    return Container(
      width: width,
      padding: EdgeInsets.symmetric(
        horizontal: 6 * zoomScale,
        vertical: 5 * zoomScale,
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
                    Expanded(
                      flex: 3,
                      child: Text(
                        hasValue
                            ? AppFormatters.formatCts(lot.cts, settings)
                            : '-',
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: fs - (1 * zoomScale),
                          fontWeight: FontWeight.w600,
                          color: hasValue ? accentColor : theme.hintColor,
                        ),
                      ),
                    ),
                    SizedBox(width: 4 * zoomScale),
                    Expanded(
                      flex: 3,
                      child: Text(
                        hasValue
                            ? AppFormatters.formatRate(
                                lot.effectiveRs, settings)
                            : '-',
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: fs - (2 * zoomScale),
                          color: theme.textTheme.bodySmall?.color,
                        ),
                      ),
                    ),
                    SizedBox(width: 4 * zoomScale),
                    Expanded(
                      flex: 4,
                      child: Text(
                        hasValue
                            ? AppFormatters.formatAmt(lot.amt, settings)
                            : '-',
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: fs - (1 * zoomScale),
                          fontWeight: FontWeight.w700,
                          color: hasValue ? accentColor : theme.hintColor,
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
            borderRadius: BorderRadius.circular(5 * zoomScale),
            child: InkWell(
              onTap: onActionTap,
              borderRadius: BorderRadius.circular(5 * zoomScale),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 8 * zoomScale,
                  vertical: 5 * zoomScale,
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
