import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';
import 'package:url_launcher/url_launcher.dart';

import '../location/location_service.dart';
import '../providers.dart';

/// One order, live. Everything shown about an order comes from the document
/// the server wrote, including its bill.
final orderProvider = StreamProvider.family<OrderModel?, String>(
  (ref, orderId) => ref.watch(orderRepositoryProvider).watch(orderId),
);

/// A shopper's orders, newest first. Keyed by user id so one account's
/// history is never shown to the next person who signs in.
final ordersForUserProvider = StreamProvider.family<List<OrderModel>, String>(
  (ref, userId) => ref.watch(orderRepositoryProvider).watchForUser(userId),
);

/// The code the shopper reads out to confirm the handover.
final handoverCodeProvider = StreamProvider.family<String?, String>(
  (ref, orderId) =>
      ref.watch(orderRepositoryProvider).watchHandoverCode(orderId),
);

/// The delivery job for an order: who is bringing it, and where they are.
final deliveryProvider = StreamProvider.family<DeliveryModel?, String>(
  (ref, deliveryId) => ref.watch(deliveryRepositoryProvider).watch(deliveryId),
);

/// Opens the phone's dialler with [phone] filled in. Returns false if the
/// device cannot do that. A provider so tests can record calls instead.
final dialerProvider = Provider<Future<bool> Function(String phone)>(
  (ref) => (phone) async {
    try {
      return await launchUrl(Uri(scheme: 'tel', path: phone));
    } catch (_) {
      return false;
    }
  },
);

/// Builds the live-tracking map: the delivery address and, once the partner
/// is sharing it, their position.
typedef TrackingMapBuilder = Widget Function({
  required MapPoint destination,
  MapPoint? partner,
});

/// A short reference the shopper can quote, e.g. "#4F9K2A".
String orderReference(String orderId) {
  final tail = orderId.length <= 6
      ? orderId
      : orderId.substring(orderId.length - 6);
  return '#${tail.toUpperCase()}';
}

/// The order's status in the shopper's words.
String orderStatusLabel(OrderModel order) {
  final pickup = order.fulfilmentType == FulfilmentType.pickupPoint;
  return switch (order.status) {
    OrderStatus.placed => 'Placing order',
    OrderStatus.confirmed => 'Confirmed',
    OrderStatus.packed => 'Packed',
    OrderStatus.outForDelivery => pickup ? 'Ready to collect' : 'On the way',
    OrderStatus.delivered => pickup ? 'Collected' : 'Delivered',
    OrderStatus.cancelled => 'Cancelled',
    OrderStatus.refunded => 'Refunded',
  };
}
