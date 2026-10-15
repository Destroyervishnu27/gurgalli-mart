import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:gurgalli_buyer/src/checkout/slots.dart';

void main() {
  const settings = CheckoutSettings(); // 8 AM to 10 PM, two-hour slots.
  List<String> labels(DateTime now, [CheckoutSettings s = settings]) => [
    for (final slot in upcomingSlots(now, s)) slotLabel(slot, now),
  ];

  group('upcomingSlots', () {
    test('offers the rest of today, then tomorrow, six at most', () {
      expect(labels(DateTime(2026, 10, 7, 15, 10)), [
        'Today, 4–6 PM',
        'Today, 6–8 PM',
        'Today, 8–10 PM',
        'Tomorrow, 8–10 AM',
        'Tomorrow, 10 AM–12 PM',
        'Tomorrow, 12–2 PM',
      ]);
    });

    test('keeps a slot in progress only while an hour of it is left', () {
      expect(labels(DateTime(2026, 10, 7, 16, 59)).first, 'Today, 4–6 PM');
      expect(labels(DateTime(2026, 10, 7, 17, 0)).first, 'Today, 6–8 PM');
    });

    test('late at night offers only tomorrow', () {
      expect(labels(DateTime(2026, 10, 7, 21, 30)).first, 'Tomorrow, 8–10 AM');
    });

    test('early in the morning starts with today\'s first slot', () {
      expect(labels(DateTime(2026, 10, 7, 6, 0)).first, 'Today, 8–10 AM');
    });

    test('follows the admin\'s opening hours and slot length', () {
      const custom = CheckoutSettings(
        slotStartHour: 9,
        slotEndHour: 18,
        slotHours: 3,
      );
      expect(labels(DateTime(2026, 10, 7, 7, 0), custom), [
        'Today, 9 AM–12 PM',
        'Today, 12–3 PM',
        'Today, 3–6 PM',
        'Tomorrow, 9 AM–12 PM',
        'Tomorrow, 12–3 PM',
        'Tomorrow, 3–6 PM',
      ]);
    });

    test('crosses a month end correctly', () {
      final slots = upcomingSlots(DateTime(2026, 10, 31, 21, 30), settings);
      expect(slots.first.start, DateTime(2026, 11, 1, 8));
    });

    test('offers nothing for nonsensical settings', () {
      final now = DateTime(2026, 10, 7, 9);
      expect(upcomingSlots(now, const CheckoutSettings(slotHours: 0)), isEmpty);
      expect(
        upcomingSlots(
          now,
          const CheckoutSettings(slotStartHour: 22, slotEndHour: 8),
        ),
        isEmpty,
      );
    });
  });

  test('slotLabel names a later date by day and month', () {
    final slot = OrderSlot(
      start: DateTime(2026, 10, 9, 16),
      end: DateTime(2026, 10, 9, 18),
    );
    expect(slotLabel(slot, DateTime(2026, 10, 7, 9)), '9 Oct, 4–6 PM');
  });
}
