import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/product_tile.dart';
import '../../checkout/checkout_controller.dart';

/// Offers, Coupons & Wallet (Requirements doc, wireframe 15): the coupons a
/// shopper can use, each with an APPLY button.
///
/// The wallet in the wireframe is not built: wallet and loyalty are planned
/// for after launch, and version 1 takes Cash on Delivery only. A note
/// stands in its place rather than a balance that could not be spent.
class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    final coupons = ref.watch(availableCouponsProvider);
    final applied = ref.watch(checkoutChoiceProvider).coupon;

    return Scaffold(
      appBar: AppBar(title: const Text('Offers & Wallet')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.account_balance_wallet_outlined),
                title: const Text('Gurgalli Mart Wallet'),
                subtitle: const Text(
                  'Wallet and cashback are coming in a later version.',
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const SectionHeader(title: 'Available Coupons'),
          ...coupons.when(
            loading: () => const [
              Padding(
                padding: EdgeInsets.all(AppSpacing.xl),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
            error: (_, _) => const [
              CatalogueMessage(
                icon: Icons.cloud_off_outlined,
                text: 'We could not load the coupons.',
              ),
            ],
            data: (coupons) => coupons.isEmpty
                ? const [
                    CatalogueMessage(
                      icon: Icons.local_offer_outlined,
                      text: 'No coupons right now. Check back soon.',
                    ),
                  ]
                : [
                    for (final coupon in coupons) ...[
                      ListTile(
                        title: Text(coupon.code, style: textTheme.titleSmall),
                        subtitle: Text(
                          [
                            if (coupon.description.isNotEmpty)
                              coupon.description,
                            if (coupon.minOrderValue > 0)
                              'Minimum order '
                                  '${formatPrice(coupon.minOrderValue)}',
                          ].join('\n'),
                        ),
                        isThreeLine:
                            coupon.description.isNotEmpty &&
                            coupon.minOrderValue > 0,
                        trailing: coupon.id == applied?.id
                            ? const Chip(
                                label: Text('APPLIED'),
                                visualDensity: VisualDensity.compact,
                              )
                            : OutlinedButton(
                                onPressed: () {
                                  ref
                                      .read(checkoutChoiceProvider.notifier)
                                      .applyCoupon(coupon);
                                  // No pop-up message: it would cover the
                                  // cart's checkout button, and the cart
                                  // and this list both show the coupon as
                                  // applied.
                                  if (context.canPop()) context.pop();
                                },
                                child: const Text('APPLY'),
                              ),
                      ),
                      const Divider(height: 1),
                    ],
                  ],
          ),
        ],
      ),
    );
  }
}
