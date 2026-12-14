import 'package:intl/intl.dart';
import '../models/lot_models.dart';

class AppFormatters {
  static double _cleanZero(double value) {
    if (!value.isFinite || value.abs() < 1e-9) return 0.0;
    return value;
  }

  static String formatCts(double value, AppSettings settings) {
    final clean = _cleanZero(value);
    final str = clean.toStringAsFixed(settings.ctsDecimals);
    return str.startsWith('-0') && double.parse(str) == 0.0
        ? 0.0.toStringAsFixed(settings.ctsDecimals)
        : str;
  }

  static String formatRate(double value, AppSettings settings) {
    final clean = _cleanZero(value);
    final pattern = settings.rateDecimals == 0 ? '#,##0' : '#,##0.00';
    final formatter = NumberFormat(pattern, 'en_IN');
    return '₹${formatter.format(clean)}';
  }

  static String formatAmt(double value, AppSettings settings) {
    final clean = _cleanZero(value);
    final formatter = NumberFormat('#,##0.##', 'en_IN');
    return '₹${formatter.format(clean)}';
  }

  static String formatPercent(double ratio) {
    final clean = _cleanZero(ratio);
    return '${(clean * 100).toStringAsFixed(2)}%';
  }

  static String formatDateTime(DateTime dt) {
    return DateFormat('dd MMM yyyy, hh:mm:ss a').format(dt);
  }

  static String formatShortDateTime(DateTime dt) {
    return DateFormat('dd MMM, hh:mm a').format(dt);
  }
}

