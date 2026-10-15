import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

// A small catalogue: two categories, three sub-categories, five products.

const groceryCategory = CategoryModel(id: 'grocery', name: 'Grocery & Staples');
const careCategory = CategoryModel(id: 'care', name: 'Personal & Baby Care');
const attaSubCategory = CategoryModel(
  id: 'atta',
  name: 'Atta & Flours',
  parentId: 'grocery',
);
const riceSubCategory = CategoryModel(
  id: 'rice',
  name: 'Rice',
  parentId: 'grocery',
);
const bathSubCategory = CategoryModel(
  id: 'bath',
  name: 'Bath & Body',
  parentId: 'care',
);

const attaProduct = ProductModel(
  id: 'atta-5kg',
  name: 'Whole Wheat Atta',
  description: 'Stone-ground whole wheat flour.',
  category: 'grocery',
  subCategory: 'atta',
  packSize: '5 kg',
  stock: 50,
  isFeatured: true,
);
const maidaProduct = ProductModel(
  id: 'maida-1kg',
  name: 'Maida',
  category: 'grocery',
  subCategory: 'atta',
  packSize: '1 kg',
  stock: 50,
);
const riceProduct = ProductModel(
  id: 'basmati-5kg',
  name: 'Basmati Rice',
  category: 'grocery',
  subCategory: 'rice',
  packSize: '5 kg',
  stock: 50,
  isFeatured: true,
);
const soapProduct = ProductModel(
  id: 'soap-4',
  name: 'Bathing Soap',
  category: 'care',
  subCategory: 'bath',
  packSize: 'Pack of 4',
  stock: 0,
);
const shampooProduct = ProductModel(
  id: 'shampoo-340',
  name: 'Shampoo',
  category: 'care',
  subCategory: 'bath',
  packSize: '340 ml',
  stock: 50,
);

const productNames = <String, String>{
  'atta-5kg': 'Whole Wheat Atta',
  'maida-1kg': 'Maida',
  'basmati-5kg': 'Basmati Rice',
  'soap-4': 'Bathing Soap',
  'shampoo-340': 'Shampoo',
};

/// What the server would resolve for a retail customer.
const retailPrices = <String, ResolvedPrice>{
  'atta-5kg': ResolvedPrice(mrp: 250, finalPrice: 212.5),
  'maida-1kg': ResolvedPrice(mrp: 52, finalPrice: 52),
  'basmati-5kg': ResolvedPrice(mrp: 650, finalPrice: 572),
  'soap-4': ResolvedPrice(mrp: 180, finalPrice: 153),
  'shampoo-340': ResolvedPrice(mrp: 250, finalPrice: 212.5),
};

class FakeCategoryRepository extends Fake implements CategoryRepository {
  List<CategoryModel> categories = const [
    groceryCategory,
    careCategory,
    attaSubCategory,
    riceSubCategory,
    bathSubCategory,
  ];

  @override
  Stream<List<CategoryModel>> watchTopLevel() => Stream.value([
    for (final category in categories)
      if (category.isTopLevel) category,
  ]);

  @override
  Stream<List<CategoryModel>> watchSubCategories(String parentId) =>
      Stream.value([
        for (final category in categories)
          if (category.parentId == parentId) category,
      ]);
}

class FakeProductRepository extends Fake implements ProductRepository {
  /// When set, searching fails with it.
  Object? searchError;

  List<ProductModel> products = const [
    attaProduct,
    maidaProduct,
    riceProduct,
    soapProduct,
    shampooProduct,
  ];

  @override
  Stream<List<ProductModel>> watchBySubCategory(String subCategoryId) =>
      Stream.value([
        for (final product in products)
          if (product.subCategory == subCategoryId) product,
      ]);

  /// Matches the way the real search does: every typed word must be the
  /// start of some word in the product's name.
  @override
  Future<List<ProductModel>> search(String query, {int limit = 60}) async {
    final error = searchError;
    if (error != null) throw error;
    final typed = searchWords(query);
    if (typed.isEmpty) return const [];
    return [
      for (final product in products)
        if (typed.every(
          (word) =>
              searchWords(product.name)
                  .any((nameWord) => nameWord.startsWith(word)),
        ))
          product,
    ];
  }

  @override
  Stream<List<ProductModel>> watchFeatured() => Stream.value([
    for (final product in products)
      if (product.isFeatured) product,
  ]);

  @override
  Stream<ProductModel?> watch(String id) =>
      Stream.value(products.where((product) => product.id == id).firstOrNull);
}

class FakeBannerRepository extends Fake implements BannerRepository {
  List<BannerModel> banners = const [
    BannerModel(
      id: 'b1',
      title: 'Groceries in minutes',
      subtitle: 'Delivered fast from your nearest store',
    ),
  ];

  @override
  Stream<List<BannerModel>> watchActive() => Stream.value(banners);
}

/// Carts in memory, with the same "emit on every save" behaviour as
/// Firestore.
class FakeCartRepository extends Fake implements CartRepository {
  final Map<String, CartModel> carts = {};
  final _changes = StreamController<String>.broadcast();

  /// When set, saving fails with it.
  Object? saveError;

  @override
  Stream<CartModel?> watch(String id) async* {
    yield carts[id];
    await for (final changed in _changes.stream) {
      if (changed == id) yield carts[id];
    }
  }

  /// Changes a cart from the server's side, as onOrderCreate does when it
  /// empties the cart of a confirmed order.
  void replace(String id, CartModel value) {
    carts[id] = value;
    _changes.add(id);
  }

  @override
  Future<void> set(String id, CartModel value) async {
    final error = saveError;
    if (error != null) throw error;
    carts[id] = value;
    _changes.add(id);
  }
}

/// Stands in for the `resolveProductPrice` Cloud Function. Like the real
/// one, it is given product ids and nothing else.
class FakePriceResolverService extends Fake implements PriceResolverService {
  Map<String, ResolvedPrice> prices = retailPrices;
  Object? error;
  final List<List<String>> requests = [];

  @override
  Future<Map<String, ResolvedPrice>> resolveMany(
    List<String> productIds,
  ) async {
    requests.add(productIds);
    final failure = error;
    if (failure != null) throw failure;
    return {
      for (final id in productIds)
        if (prices.containsKey(id)) id: prices[id]!,
    };
  }
}
