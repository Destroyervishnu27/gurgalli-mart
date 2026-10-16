import 'model_utils.dart';

class CartItem {
  const CartItem({required this.productId, required this.qty});

  factory CartItem.fromMap(Map<String, dynamic> map) => CartItem(
    productId: map['productId'] as String? ?? '',
    qty: toInt(map['qty']),
  );

  final String productId;
  final int qty;

  Map<String, dynamic> toMap() => {'productId': productId, 'qty': qty};
}

/// A user's cart. Holds product ids and quantities only: prices are resolved
/// server-side when the cart is shown and again when the order is placed.
class CartModel {
  const CartModel({
    required this.userId,
    this.items = const [],
    this.updatedAt,
  });

  factory CartModel.fromMap(String userId, Map<String, dynamic> map) =>
      CartModel(
        userId: userId,
        items: [
          for (final item in map['items'] as List? ?? const [])
            CartItem.fromMap(toStringMap(item)),
        ],
        updatedAt: toDateTime(map['updatedAt']),
      );

  final String userId;
  final List<CartItem> items;
  final DateTime? updatedAt;

  bool get isEmpty => items.isEmpty;

  int get totalQuantity => items.fold(0, (total, item) => total + item.qty);

  int quantityOf(String productId) {
    for (final item in items) {
      if (item.productId == productId) return item.qty;
    }
    return 0;
  }

  /// Returns a copy with [productId] set to [qty]; a quantity of zero or
  /// less removes the item.
  CartModel withQuantity(String productId, int qty, {DateTime? now}) {
    // A changed item keeps its place in the list; only a new one goes last.
    final isNew = items.every((item) => item.productId != productId);
    final updated = [
      for (final item in items)
        if (item.productId != productId)
          item
        else if (qty > 0)
          CartItem(productId: productId, qty: qty),
      if (isNew && qty > 0) CartItem(productId: productId, qty: qty),
    ];
    return CartModel(
      userId: userId,
      items: updated,
      updatedAt: now ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'items': [for (final item in items) item.toMap()],
    'updatedAt': toTimestamp(updatedAt),
  };
}
