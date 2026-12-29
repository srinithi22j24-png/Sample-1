import 'package:intl/intl.dart';

abstract final class AppFormatters {
  static final DateFormat _shortDate = DateFormat('dd MMM yyyy');

  static String date(DateTime value) => _shortDate.format(value);

  static String currencyMinor(int minorUnits, {String symbol = '₹'}) {
    final major = minorUnits / 100.0;
    return '$symbol${major.toStringAsFixed(major % 1 == 0 ? 0 : 2)}';
  }
}
