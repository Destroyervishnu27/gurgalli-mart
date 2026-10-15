import 'package:gurgalli_shared/gurgalli_shared.dart';

/// A short reference the partner can quote, e.g. "#4F9K2A". It is the same
/// one the buyer sees for the order.
String orderReference(String orderId) {
  final tail = orderId.length <= 6
      ? orderId
      : orderId.substring(orderId.length - 6);
  return '#${tail.toUpperCase()}';
}

/// A distance as the partner reads it: "850 m" or "2.1 km".
String formatDistance(double km) =>
    km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(1)} km';

/// The deliveries completed on the same calendar day as [now].
List<DeliveryModel> deliveredToday(List<DeliveryModel> all, DateTime now) =>
    _deliveredSince(all, DateTime(now.year, now.month, now.day));

/// The deliveries completed in the last seven days, today included.
List<DeliveryModel> deliveredThisWeek(List<DeliveryModel> all, DateTime now) =>
    _deliveredSince(all, DateTime(now.year, now.month, now.day - 6));

List<DeliveryModel> _deliveredSince(List<DeliveryModel> all, DateTime start) {
  final done = [
    for (final delivery in all)
      if (delivery.status == DeliveryStatus.delivered &&
          delivery.deliveredAt != null &&
          !delivery.deliveredAt!.isBefore(start))
        delivery,
  ];
  return done..sort((a, b) => b.deliveredAt!.compareTo(a.deliveredAt!));
}

/// What a set of deliveries paid in total.
double totalEarning(List<DeliveryModel> deliveries) =>
    deliveries.fold(0, (sum, delivery) => sum + delivery.earning);
