import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

void main() {
  group('formatPrice', () {
    test('shows whole rupees without paise', () {
      expect(formatPrice(212), '₹212');
      expect(formatPrice(212.0), '₹212');
      expect(formatPrice(0), '₹0');
    });

    test('shows paise only when the amount has them', () {
      expect(formatPrice(212.5), '₹212.50');
      expect(formatPrice(99.99), '₹99.99');
    });

    test('rounds to the nearest paisa', () {
      expect(formatPrice(211.999), '₹212');
      expect(formatPrice(10.126), '₹10.13');
    });

    test('uses Indian digit grouping', () {
      expect(formatPrice(1250), '₹1,250');
      expect(formatPrice(125000), '₹1,25,000');
      expect(formatPrice(12500000.5), '₹1,25,00,000.50');
    });
  });

  group('discountLabel', () {
    test('matches the retail example in the requirements document', () {
      expect(discountLabel(mrp: 250, finalPrice: 212), '15% OFF');
    });

    test('matches the wholesale example in the requirements document', () {
      expect(discountLabel(mrp: 250, finalPrice: 180), '28% OFF');
    });

    test('is null when there is no discount', () {
      expect(discountLabel(mrp: 250, finalPrice: 250), isNull);
      expect(discountLabel(mrp: 250, finalPrice: 260), isNull);
    });

    test('is null when the discount rounds below one percent', () {
      expect(discountLabel(mrp: 1000, finalPrice: 999), isNull);
    });

    test('is null for a zero MRP', () {
      expect(discountLabel(mrp: 0, finalPrice: 0), isNull);
    });
  });
}
