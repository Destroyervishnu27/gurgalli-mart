import 'package:gurgalli_shared/gurgalli_shared.dart';

/// The delivery or pickup windows a shopper can still choose: today's
/// remaining ones, then tomorrow's, at most [max].
///
/// A window is offered only while at least an hour of it is left. The
/// opening hours and window length come from the admin's checkout settings.
List<OrderSlot> upcomingSlots(
  DateTime now,
  CheckoutSettings settings, {
  int max = 6,
}) {
  final length = settings.slotHours;
  if (length <= 0 || settings.slotStartHour >= settings.slotEndHour) {
    return const [];
  }
  final cutoff = now.add(const Duration(hours: 1));
  final slots = <OrderSlot>[];
  for (var day = 0; day <= 1; day++) {
    for (
      var hour = settings.slotStartHour;
      hour + length <= settings.slotEndHour;
      hour += length
    ) {
      final start = DateTime(now.year, now.month, now.day + day, hour);
      final end = start.add(Duration(hours: length));
      if (end.isAfter(cutoff)) slots.add(OrderSlot(start: start, end: end));
      if (slots.length == max) return slots;
    }
  }
  return slots;
}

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

String _hour(DateTime time, {required bool withPeriod}) {
  final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minutes = time.minute == 0
      ? ''
      : ':${time.minute.toString().padLeft(2, '0')}';
  return '$hour12$minutes${withPeriod ? (time.hour < 12 ? ' AM' : ' PM') : ''}';
}

/// "Today, 4–6 PM", "Tomorrow, 10 AM–12 PM", or "9 Oct, 4–6 PM".
String slotLabel(OrderSlot slot, DateTime now) {
  final start = slot.start;
  final end = slot.end;
  final days = DateTime(
    start.year,
    start.month,
    start.day,
  ).difference(DateTime(now.year, now.month, now.day)).inDays;
  final day = switch (days) {
    0 => 'Today',
    1 => 'Tomorrow',
    _ => '${start.day} ${_months[start.month - 1]}',
  };
  final samePeriod = (start.hour < 12) == (end.hour < 12);
  return '$day, ${_hour(start, withPeriod: !samePeriod)}–'
      '${_hour(end, withPeriod: true)}';
}

/// "7 Oct, 3:10 PM", for order lists.
String shortDateTime(DateTime time) =>
    '${time.day} ${_months[time.month - 1]}, ${_hour(time, withPeriod: true)}';
