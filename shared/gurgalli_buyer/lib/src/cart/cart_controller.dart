import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../providers.dart';

/// The signed-in shopper's cart, kept in `carts/{uid}` so it follows them
/// across devices. It holds product ids and quantities only; prices are
/// resolved by the server when shown and again when the order is placed.
final cartProvider = NotifierProvider<CartController, CartModel>(
  CartController.new,
);

class CartController extends Notifier<CartModel> {
  late CartRepository _repository;
  StreamSubscription<CartModel?>? _subscription;
  String? _uid;

  @override
  CartModel build() {
    final session = ref.watch(sessionProvider);
    _repository = ref.watch(cartRepositoryProvider);

    void followSignedInUser() {
      final uid = session.user?.uid;
      if (uid != _uid) state = _watch(uid);
    }

    session.addListener(followSignedInUser);
    ref.onDispose(() {
      session.removeListener(followSignedInUser);
      _subscription?.cancel();
    });
    return _watch(session.user?.uid);
  }

  /// Switches to [uid]'s cart, and returns the empty cart to show until the
  /// saved one arrives.
  CartModel _watch(String? uid) {
    _uid = uid;
    _subscription?.cancel();
    _subscription = uid == null
        ? null
        : _repository
              .watch(uid)
              .listen(
                (cart) => state = cart ?? CartModel(userId: uid),
                onError: (Object error) =>
                    debugPrint('Cart stream failed: $error'),
              );
    return CartModel(userId: uid ?? '');
  }

  /// Adds every item of a past order to the cart, on top of what is
  /// already there. Only ids and quantities are copied: the prices are
  /// resolved afresh, so a reorder is charged today's price.
  Future<void> addAll(Iterable<({String productId, int qty})> items) async {
    final uid = _uid;
    if (uid == null) return;
    final previous = state;
    var updated = previous;
    for (final item in items) {
      updated = updated.withQuantity(
        item.productId,
        updated.quantityOf(item.productId) + item.qty,
      );
    }
    state = updated;
    try {
      await _repository.set(uid, updated);
    } catch (error) {
      debugPrint('Cart save failed: $error');
      if (ref.mounted && identical(state, updated)) state = previous;
      rethrow;
    }
  }

  /// Sets how many of a product are in the cart; zero removes it. The
  /// screen updates at once and the change is then saved.
  Future<void> setQuantity(String productId, int quantity) async {
    final uid = _uid;
    if (uid == null) return;
    final previous = state;
    final updated = previous.withQuantity(productId, quantity);
    state = updated;
    try {
      await _repository.set(uid, updated);
    } catch (error) {
      debugPrint('Cart save failed: $error');
      if (ref.mounted && identical(state, updated)) state = previous;
      rethrow;
    }
  }
}
