import 'package:intl/intl.dart';

final NumberFormat _wholeRupees = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 0,
);

final NumberFormat _rupeesAndPaise = NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
);

/// Formats an amount in rupees with Indian digit grouping: `₹212`,
/// `₹212.50`, `₹1,25,000`. Paise are shown only when the amount has them.
String formatPrice(num amount) {
  final rounded = (amount * 100).round() / 100;
  return rounded == rounded.roundToDouble()
      ? _wholeRupees.format(rounded)
      : _rupeesAndPaise.format(rounded);
}

/// The "15% OFF" badge text for an already-resolved price pair, or null when
/// there is no discount worth showing. This only describes the two numbers
/// the server returned; it never decides a price.
String? discountLabel({required double mrp, required double finalPrice}) {
  if (mrp <= 0 || finalPrice >= mrp) return null;
  final percent = ((mrp - finalPrice) / mrp * 100).round();
  return percent < 1 ? null : '$percent% OFF';
}
