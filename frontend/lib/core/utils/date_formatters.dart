import 'package:intl/intl.dart';

class DateFormatters {
  DateFormatters._();

  static final DateFormat _shortDate = DateFormat('MMM d, y');
  static final DateFormat _weekdayDate = DateFormat('EEE, MMM d');
  static final DateFormat _time = DateFormat('h:mm a');
  static final DateFormat _dateTime = DateFormat('EEE, MMM d • h:mm a');
  static final NumberFormat _currency = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static String shortDate(DateTime dt) => _shortDate.format(dt);
  static String weekdayDate(DateTime dt) => _weekdayDate.format(dt);
  static String time(DateTime dt) => _time.format(dt);
  static String dateTime(DateTime dt) => _dateTime.format(dt);
  static String currency(double amount) => _currency.format(amount);

  static String timer(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    final hours = duration.inHours;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }
}
