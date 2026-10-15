import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

import '../providers.dart';

// Live views of the catalogue. Products carry no price: see price_cache.dart.

final bannersProvider = StreamProvider<List<BannerModel>>(
  (ref) => ref.watch(bannerRepositoryProvider).watchActive(),
);

final topCategoriesProvider = StreamProvider<List<CategoryModel>>(
  (ref) => ref.watch(categoryRepositoryProvider).watchTopLevel(),
);

final subCategoriesProvider =
    StreamProvider.family<List<CategoryModel>, String>(
      (ref, categoryId) =>
          ref.watch(categoryRepositoryProvider).watchSubCategories(categoryId),
    );

final productsBySubCategoryProvider =
    StreamProvider.family<List<ProductModel>, String>(
      (ref, subCategoryId) => ref
          .watch(productRepositoryProvider)
          .watchBySubCategory(subCategoryId),
    );

/// The products the admin picked for "Best Deals For You".
final featuredProductsProvider = StreamProvider<List<ProductModel>>(
  (ref) => ref.watch(productRepositoryProvider).watchFeatured(),
);

final productProvider = StreamProvider.family<ProductModel?, String>(
  (ref, productId) => ref.watch(productRepositoryProvider).watch(productId),
);
