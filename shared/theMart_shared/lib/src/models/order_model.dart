import 'address_model.dart';
import 'enums.dart';
import 'model_utils.dart';

/// One line of an order, with the price as resolved by the server at the
/// moment the order was placed.
class OrderItem {
  const OrderItem({
    required this.productId,
    required this.name,
    this.image,
    required this.qty,
    required this.mrp,
    required this.unitPrice,
  });

  factory OrderItem.fromMap(Map<String, dynamic> map) => OrderItem(
    productId: map['productId'] as String? ?? '',
    name: map['name'] as String? ?? '',
    image: map['image'] as String?,
    qty: toInt(map['qty']),
    mrp: toDouble(map['mrp']),
    unitPrice: toDouble(map['unitPrice']),
  );

  final String productId;
  final String name;
  final String? image;
  final int qty;
  final double mrp;
  final double unitPrice;

  Map<String, dynamic> toMap() => {
    'productId': productId,
    'name': name,
    'image': image,
    'qty': qty,
    'mrp': mrp,
    'unitPrice': unitPrice,
  };
}

/// The itemised bill. Written only by Cloud Functions; clients read it.
class OrderTotals {
  const OrderTotals({
    required this.itemTotal,
    this.deliveryFee = 0,
    this.handlingFee = 0,
    this.taxes = 0,
    this.discount = 0,
    required this.grandTotal,
  });

  factory OrderTotals.fromMap(Map<String, dynamic> map) => OrderTotals(
    itemTotal: toDouble(map['itemTotal']),
    deliveryFee: toDouble(map['deliveryFee']),
    handlingFee: toDouble(map['handlingFee']),
    taxes: toDouble(map['taxes']),
    discount: toDouble(map['discount']),
    grandTotal: toDouble(map['grandTotal']),
  );

  final double itemTotal;
  final double deliveryFee;
  final double handlingFee;
  final double taxes;
  final double discount;
  final double grandTotal;

  Map<String, dynamic> toMap() => {
    'itemTotal': itemTotal,
    'deliveryFee': deliveryFee,
    'handlingFee': handlingFee,
    'taxes': taxes,
    'discount': discount,
    'grandTotal': grandTotal,
  };
}

/// A delivery or pickup window the buyer chose. An order with no slot is
/// wanted as soon as possible.
class OrderSlot {
  const OrderSlot({required this.start, required this.end});

  /// Reads a stored slot, or returns null if there is none.
  static OrderSlot? fromMap(Object? value) {
    final map = toStringMap(value);
    final start = toDateTime(map['start']);
    final end = toDateTime(map['end']);
    return start == null || end == null
        ? null
        : OrderSlot(start: start, end: end);
  }

  final DateTime start;
  final DateTime end;

  Map<String, dynamic> toMap() => {
    'start': toTimestamp(start),
    'end': toTimestamp(end),
  };
}

/// The buyer's rating of a delivered order.
class OrderRating {
  const OrderRating({required this.stars, this.comment = '', this.ratedAt});

  /// Reads a stored rating, or returns null if the order is not rated.
  static OrderRating? fromMap(Object? value) {
    if (value is! Map) return null;
    final map = toStringMap(value);
    return OrderRating(
      stars: toInt(map['stars']),
      comment: map['comment'] as String? ?? '',
      ratedAt: toDateTime(map['ratedAt']),
    );
  }

  /// 1 to 5.
  final int stars;
  final String comment;
  final DateTime? ratedAt;

  Map<String, dynamic> toMap() => {
    'stars': stars,
    'comment': comment,
    'ratedAt': toTimestamp(ratedAt),
  };
}

class OrderModel {
  const OrderModel({
    required this.id,
    required this.userId,
    required this.accountTypeAtOrder,
    this.items = const [],
    this.status = OrderStatus.placed,
    this.fulfilmentType = FulfilmentType.homeDelivery,
    this.address,
    this.pickupZoneId,
    this.slot,
    this.zoneId,
    this.storeId,
    this.paymentMethod,
    this.paymentId,
    this.couponCode,
    this.deliveryPartnerId,
    this.deliveryId,
    this.cancelReason,
    this.cancelMessage,
    this.rating,
    required this.totals,
    this.createdAt,
  });

  factory OrderModel.fromMap(String id, Map<String, dynamic> map) => OrderModel(
    id: id,
    userId: map['userId'] as String? ?? '',
    accountTypeAtOrder: enumByName(
      AccountType.values,
      map['accountTypeAtOrder'],
      AccountType.customer,
    ),
    items: [
      for (final item in map['items'] as List? ?? const [])
        OrderItem.fromMap(toStringMap(item)),
    ],
    status: enumByName(OrderStatus.values, map['status'], OrderStatus.placed),
    fulfilmentType: enumByName(
      FulfilmentType.values,
      map['fulfilmentType'],
      FulfilmentType.homeDelivery,
    ),
    address: map['address'] == null
        ? null
        : AddressModel.fromMap(toStringMap(map['address'])),
    pickupZoneId: map['pickupZoneId'] as String?,
    slot: OrderSlot.fromMap(map['slot']),
    zoneId: map['zoneId'] as String?,
    storeId: map['storeId'] as String?,
    paymentMethod: enumByNameOrNull(PaymentMethod.values, map['paymentMethod']),
    paymentId: map['paymentId'] as String?,
    couponCode: map['couponCode'] as String?,
    deliveryPartnerId: map['deliveryPartnerId'] as String?,
    deliveryId: map['deliveryId'] as String?,
    cancelReason: map['cancelReason'] as String?,
    cancelMessage: map['cancelMessage'] as String?,
    rating: OrderRating.fromMap(map['rating']),
    totals: OrderTotals.fromMap(toStringMap(map['totals'])),
    createdAt: toDateTime(map['createdAt']),
  );

  final String id;
  final String userId;
  final AccountType accountTypeAtOrder;
  final List<OrderItem> items;
  final OrderStatus status;
  final FulfilmentType fulfilmentType;

  /// Delivery address; null for a Pickup Point order.
  final AddressModel? address;

  /// For a Pickup Point order, the zone whose store the buyer collects
  /// from.
  final String? pickupZoneId;

  /// The chosen delivery or pickup window; null means as soon as possible.
  final OrderSlot? slot;

  /// Set by the backend: the zone and store fulfilling the order.
  final String? zoneId;
  final String? storeId;

  final PaymentMethod? paymentMethod;
  final String? paymentId;

  /// The coupon the server applied, if any; its saving is in
  /// `totals.discount`.
  final String? couponCode;

  /// Set by the backend once a delivery partner has been offered the order.
  final String? deliveryPartnerId;
  final String? deliveryId;

  /// Why the backend cancelled the order: a short code (e.g.
  /// "out-of-stock", "not-serviceable") and a sentence to show the buyer.
  final String? cancelReason;
  final String? cancelMessage;

  /// Null until the buyer rates the delivered order.
  final OrderRating? rating;
  final OrderTotals totals;
  final DateTime? createdAt;

  bool get isActive =>
      status != OrderStatus.delivered &&
      status != OrderStatus.cancelled &&
      status != OrderStatus.refunded;

  Map<String, dynamic> toMap() => {
    'userId': userId,
    'accountTypeAtOrder': accountTypeAtOrder.name,
    'items': [for (final item in items) item.toMap()],
    'status': status.name,
    'fulfilmentType': fulfilmentType.name,
    'address': address?.toMap(),
    'pickupZoneId': pickupZoneId,
    'slot': slot?.toMap(),
    'zoneId': zoneId,
    'storeId': storeId,
    'paymentMethod': paymentMethod?.name,
    'paymentId': paymentId,
    'couponCode': couponCode,
    'deliveryPartnerId': deliveryPartnerId,
    'deliveryId': deliveryId,
    'cancelReason': cancelReason,
    'cancelMessage': cancelMessage,
    'rating': rating?.toMap(),
    'totals': totals.toMap(),
    'createdAt': toTimestamp(createdAt),
  };
}
