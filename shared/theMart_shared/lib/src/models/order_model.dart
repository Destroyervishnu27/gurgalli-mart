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

class OrderModel {
  const OrderModel({
    required this.id,
    required this.userId,
    required this.accountTypeAtOrder,
    this.items = const [],
    this.status = OrderStatus.placed,
    this.fulfilmentType = FulfilmentType.homeDelivery,
    this.address,
    this.paymentId,
    this.deliveryPartnerId,
    this.deliveryId,
    this.cancelReason,
    this.cancelMessage,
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
    paymentId: map['paymentId'] as String?,
    deliveryPartnerId: map['deliveryPartnerId'] as String?,
    deliveryId: map['deliveryId'] as String?,
    cancelReason: map['cancelReason'] as String?,
    cancelMessage: map['cancelMessage'] as String?,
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
  final String? paymentId;

  /// Set by the backend once a delivery partner has been offered the order.
  final String? deliveryPartnerId;
  final String? deliveryId;

  /// Why the backend cancelled the order: a short code (e.g.
  /// "out-of-stock", "not-serviceable") and a sentence to show the buyer.
  final String? cancelReason;
  final String? cancelMessage;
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
    'paymentId': paymentId,
    'deliveryPartnerId': deliveryPartnerId,
    'deliveryId': deliveryId,
    'cancelReason': cancelReason,
    'cancelMessage': cancelMessage,
    'totals': totals.toMap(),
    'createdAt': toTimestamp(createdAt),
  };
}
