/// Display formatting shared by every screen.
///
/// Amounts follow Tunisian invoices: three decimals (millimes), a comma as the
/// decimal separator and a thin space between thousands: `1 984,933`.
library;

const _thinSpace = ' ';
const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
const _monthsLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

/// Parses an amount coming from the API (num, "1984.933" or "1984,933").
double? parseAmount(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString().replaceAll(',', '.').trim());
}

/// `1984.933` -> `1 984,933`. Returns `–` when there is no amount.
String formatAmount(dynamic value, {int decimals = 3}) {
  final amount = parseAmount(value);
  if (amount == null) return '–';
  final negative = amount < 0;
  final fixed = amount.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  final whole = parts[0];
  final buffer = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) buffer.write(_thinSpace);
    buffer.write(whole[i]);
  }
  final decimalsPart = parts.length > 1 ? ',${parts[1]}' : '';
  return '${negative ? '−' : ''}$buffer$decimalsPart';
}

/// `12 Nov`
String formatShortDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]}';

/// `12 Nov 2026`
String formatDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';

/// `November`
String monthName(DateTime date) => _monthsLong[date.month - 1];

/// Formats an ISO date string from the API (`2024-01-12`) as `12 Jan 2024`;
/// returns the input unchanged when it is not a date.
String formatApiDate(dynamic value) {
  if (value == null) return '–';
  final parsed = DateTime.tryParse(value.toString());
  return parsed == null ? value.toString() : formatDate(parsed);
}
