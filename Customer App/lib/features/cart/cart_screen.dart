import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../cart/cart_controller.dart';
import '../../catalogue/product_tile.dart';

/// Placeholder Cart tab: it reports what is in the cart so adding products
/// can be seen to work. The real cart, bill, and checkout are the next slice
/// of Phase 3.
class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(cartProvider.select((cart) => cart.totalQuantity));

    return Scaffold(
      appBar: AppBar(title: const Text('Cart')),
      body: CatalogueMessage(
        icon: Icons.shopping_cart_outlined,
        text: count == 0
            ? 'Your cart is empty.'
            : '$count ${count == 1 ? 'item' : 'items'} in your cart.\n'
                  'Checkout is coming next.',
      ),
    );
  }
}
