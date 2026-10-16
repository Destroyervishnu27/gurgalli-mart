import 'package:flutter/material.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

/// A short reference to quote, e.g. "#4F9K2A". It is the same one the
/// buyer and the delivery partner see.
String orderReference(String orderId) {
  final tail = orderId.length <= 6
      ? orderId
      : orderId.substring(orderId.length - 6);
  return '#${tail.toUpperCase()}';
}

/// The order's status in the store's words.
String orderStatusLabel(OrderModel order) {
  final pickup = order.fulfilmentType == FulfilmentType.pickupPoint;
  return switch (order.status) {
    OrderStatus.placed => 'Placing',
    OrderStatus.confirmed => 'New',
    OrderStatus.packed => 'Packed',
    OrderStatus.outForDelivery =>
      pickup ? 'Ready to collect' : 'Out for delivery',
    OrderStatus.delivered => pickup ? 'Collected' : 'Delivered',
    OrderStatus.cancelled => 'Cancelled',
    OrderStatus.refunded => 'Refunded',
  };
}

Color orderStatusColor(BuildContext context, OrderStatus status) =>
    switch (status) {
      OrderStatus.delivered => AppColors.success,
      OrderStatus.cancelled || OrderStatus.refunded => AppColors.error,
      _ => context.brand.primary,
    };

/// "Retail" or "Wholesale", by the account that placed the order.
String orderTypeLabel(OrderModel order) =>
    order.accountTypeAtOrder == AccountType.wholesaler ? 'Wholesale' : 'Retail';

/// What to call a buyer in a table: their business, their name, or failing
/// both their phone number.
String buyerLabel(UserModel? user) {
  if (user == null) return 'Unknown';
  final business = user.businessName ?? '';
  if (business.isNotEmpty) return business;
  return user.name.isNotEmpty ? user.name : user.phone;
}

/// Whether the order counts towards sales: not cancelled and not refunded.
bool countsAsSale(OrderModel order) =>
    order.status != OrderStatus.cancelled &&
    order.status != OrderStatus.refunded &&
    order.status != OrderStatus.placed;

bool isSameDay(DateTime? a, DateTime b) =>
    a != null && a.year == b.year && a.month == b.month && a.day == b.day;
