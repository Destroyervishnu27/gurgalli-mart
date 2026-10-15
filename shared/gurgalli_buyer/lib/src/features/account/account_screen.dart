import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../buyer_config.dart';
import '../../cart/cart_controller.dart';
import '../../orders/order_providers.dart';
import '../../providers.dart';
import '../../router.dart';
import '../orders/orders_screen.dart';

/// Account / Profile (Requirements doc, Customer wireframe 13 and Wholesaler
/// wireframe 10): who is signed in, their recent orders with one-tap
/// reorder, and account actions. In the Wholesaler App it leads with the
/// business and its approval status.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 60,
          decoration: const InputDecoration(hintText: 'Full name'),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final trimmed = name?.trim();
    if (trimmed == null || trimmed.isEmpty || trimmed == current) return;
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(sessionProvider).updateName(trimmed);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('We could not save your name.')),
      );
    }
  }

  Future<void> _reorder(
    BuildContext context,
    WidgetRef ref,
    OrderModel order,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(cartProvider.notifier).addAll([
        for (final item in order.items)
          (productId: item.productId, qty: item.qty),
      ]);
      if (context.mounted) context.go(Routes.cart);
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('We could not add those items. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final user = session.user;
          if (user == null) return const SizedBox.shrink();
          final address = session.deliveryAddress;
          final wholesale = ref.watch(buyerConfigProvider).isWholesale;
          final recent =
              ref.watch(ordersForUserProvider(user.uid)).value ??
              const <OrderModel>[];

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            children: [
              ListTile(
                leading: const CircleAvatar(
                  radius: 28,
                  child: Icon(Icons.person, size: 32),
                ),
                title: Text(
                  wholesale && (user.businessName ?? '').isNotEmpty
                      ? user.businessName!
                      : (user.name.isEmpty ? 'Add your name' : user.name),
                  style: textTheme.titleMedium,
                ),
                subtitle: Text(user.phone),
                trailing: IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Edit name',
                  onPressed: () => _editName(context, ref, user.name),
                ),
              ),
              if (wholesale)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.lg,
                  ),
                  child: Card(
                    child: ListTile(
                      title: const Text('Approval Status'),
                      subtitle: (user.gstin ?? '').isEmpty
                          ? null
                          : Text('GSTIN ${user.gstin}'),
                      trailing: Chip(
                        label: Text(
                          user.isApprovedWholesaler ? 'Approved' : 'Pending',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                ),
              if (recent.isNotEmpty) ...[
                SectionHeader(
                  title: 'Recent Orders',
                  actionLabel: 'See all',
                  onAction: () => context.go(Routes.orders),
                ),
                for (final order in recent.take(2))
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.sm,
                    ),
                    child: OrderSummaryCard(
                      order: order,
                      trailing: order.items.isEmpty
                          ? null
                          : TextButton(
                              onPressed: () => _reorder(context, ref, order),
                              child: const Text('Reorder'),
                            ),
                    ),
                  ),
              ],
              SectionHeader(title: wholesale ? 'Business Account' : 'Account'),
              if (wholesale && (user.businessAddress ?? '').isNotEmpty) ...[
                ListTile(
                  leading: const Icon(Icons.storefront_outlined),
                  title: const Text('Business address'),
                  subtitle: Text(user.businessAddress!),
                ),
                const Divider(height: 1),
              ],
              ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: const Text('Delivery address'),
                subtitle: Text(
                  address == null
                      ? ''
                      : [
                          address.line1,
                          if ((address.line2 ?? '').isNotEmpty) address.line2!,
                          address.city,
                          address.pincode,
                        ].join(', '),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: session.changeDeliveryAddress,
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.local_offer_outlined),
                title: const Text('Offers & coupons'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(Routes.offers),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.receipt_long_outlined),
                title: const Text('My orders'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.go(Routes.orders),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.logout),
                title: const Text('Sign out'),
                onTap: session.signOut,
              ),
            ],
          );
        },
      ),
    );
  }
}
