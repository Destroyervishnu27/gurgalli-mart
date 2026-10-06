import 'package:flutter/material.dart';

import '../../catalogue/product_tile.dart';

/// Placeholder Orders tab. Order history and tracking are built in a later
/// slice of Phase 3.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: const CatalogueMessage(
        icon: Icons.receipt_long_outlined,
        text: 'Your orders will appear here.',
      ),
    );
  }
}
