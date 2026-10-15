import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../../catalogue/catalogue_providers.dart';
import '../../catalogue/price_cache.dart';
import '../../catalogue/product_tile.dart';
import '../../providers.dart';
import '../../router.dart';

/// Home (Requirements doc, wireframe 5): the delivery address, promo
/// banners, the top-level categories, and the admin's picked deals. This app
/// only ever shows its own kind of price, so there is no mode toggle.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        titleSpacing: AppSpacing.lg,
        toolbarHeight: 64,
        title: ListenableBuilder(
          listenable: session,
          builder: (context, _) {
            final address = session.deliveryAddress;
            final place = address == null
                ? ''
                : [
                    if ((address.line2 ?? '').isNotEmpty) address.line2!,
                    address.city,
                  ].join(', ');
            return InkWell(
              onTap: session.changeDeliveryAddress,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'GURGALLI MART',
                    style: textTheme.titleMedium?.copyWith(
                      color: AppColors.textOnPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          address == null ? '' : '${address.label} - $place',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: AppColors.textOnPrimary.withValues(
                              alpha: 0.9,
                            ),
                          ),
                        ),
                      ),
                      const Icon(Icons.keyboard_arrow_down, size: 18),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xl),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              0,
            ),
            child: TextField(
              readOnly: true,
              onTap: () => context.push(Routes.search),
              decoration: const InputDecoration(
                hintText: 'Search for atta, milk, fruits...',
                prefixIcon: Icon(Icons.search),
              ),
            ),
          ),
          const _Banners(),
          SectionHeader(
            title: 'Shop by Category',
            actionLabel: 'See all',
            onAction: () => context.go(Routes.categories),
          ),
          const _CategoryRow(),
          const SizedBox(height: AppSpacing.sm),
          SectionHeader(
            title: 'Best Deals For You',
            actionLabel: 'See all',
            onAction: () => context.push(Routes.deals),
          ),
          const _DealsRow(),
        ],
      ),
    );
  }
}

class _Banners extends ConsumerStatefulWidget {
  const _Banners();

  @override
  ConsumerState<_Banners> createState() => _BannersState();
}

class _BannersState extends ConsumerState<_Banners> {
  final _pageController = PageController(viewportFraction: 0.92);

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final banners = ref.watch(bannersProvider).value ?? const <BannerModel>[];
    if (banners.isEmpty) return const SizedBox(height: AppSpacing.sm);
    final textTheme = Theme.of(context).textTheme;

    return SizedBox(
      height: 148,
      child: PageView.builder(
        controller: _pageController,
        itemCount: banners.length,
        itemBuilder: (context, index) {
          final banner = banners[index];
          return Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xs,
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.xs,
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if ((banner.imageUrl ?? '').isNotEmpty)
                    AppImage(url: banner.imageUrl)
                  else
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [AppColors.primary, AppColors.primaryDark],
                        ),
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          banner.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleLarge?.copyWith(
                            color: AppColors.textOnPrimary,
                          ),
                        ),
                        if ((banner.subtitle ?? '').isNotEmpty)
                          Text(
                            banner.subtitle!,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textOnPrimary.withValues(
                                alpha: 0.9,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CategoryRow extends ConsumerWidget {
  const _CategoryRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(topCategoriesProvider);

    return SizedBox(
      height: 116,
      child: categories.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const CatalogueMessage(
          icon: Icons.cloud_off_outlined,
          text: 'We could not load the categories.',
        ),
        data: (categories) => ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          itemCount: categories.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.xs),
          itemBuilder: (context, index) => SizedBox(
            width: 88,
            child: CategoryTile(
              category: categories[index],
              onTap: () =>
                  context.go(Routes.categoriesFor(categories[index].id)),
            ),
          ),
        ),
      ),
    );
  }
}

class _DealsRow extends ConsumerWidget {
  const _DealsRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final deals = ref.watch(featuredProductsProvider);

    return SizedBox(
      height: 290,
      child: deals.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => const CatalogueMessage(
          icon: Icons.cloud_off_outlined,
          text: 'We could not load the deals.',
        ),
        data: (products) {
          if (products.isEmpty) {
            return const CatalogueMessage(
              icon: Icons.local_offer_outlined,
              text: 'No deals right now. Check back soon.',
            );
          }
          ref.read(pricesProvider.notifier).ensure(products.map((p) => p.id));
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            itemCount: products.length,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
            itemBuilder: (context, index) => SizedBox(
              width: 164,
              child: ProductTile(product: products[index]),
            ),
          );
        },
      ),
    );
  }
}
