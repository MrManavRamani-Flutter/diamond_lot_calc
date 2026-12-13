import 'package:intl/intl.dart';
import '../models/lot_models.dart';

class AppFormatters {
  static String formatCts(double value, AppSettings settings) {
    return value.toStringAsFixed(settings.ctsDecimals);
  }

  static String formatRate(double value, AppSettings settings) {
    final locale = settings.currencyCode == 'INR' ? 'en_IN' : 'en_US';
    final pattern = settings.rateDecimals == 0 ? '#,##0' : '#,##0.00';
    final formatter = NumberFormat(pattern, locale);
    return '${settings.currencySymbol}${formatter.format(value)}';
  }

  static String formatAmt(double value, AppSettings settings) {
    final locale = settings.currencyCode == 'INR' ? 'en_IN' : 'en_US';
    final formatter = NumberFormat('#,##0.##', locale);
    return '${settings.currencySymbol}${formatter.format(value)}';
  }

  static String formatPercent(double ratio) {
    return '${(ratio * 100).toStringAsFixed(2)}%';
  }

  static String formatDateTime(DateTime dt) {
    return DateFormat('dd MMM yyyy, hh:mm:ss a').format(dt);
  }
}

