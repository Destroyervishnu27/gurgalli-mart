import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/address_model.dart';
import '../models/banner_model.dart';
import '../models/cart_model.dart';
import '../models/category_model.dart';
import '../models/checkout_settings.dart';
import '../models/coupon_model.dart';
import '../models/delivery_model.dart';
import '../models/delivery_partner_model.dart';
import '../models/enums.dart';
import '../models/order_model.dart';
import '../models/payment_model.dart';
import '../models/product_model.dart';
import '../models/product_pricing_model.dart';
import '../models/user_model.dart';
import '../models/withdrawal_model.dart';
import '../models/zone_model.dart';
import '../utils/search_words.dart';
import 'firebase_config.dart';
import 'firestore_repository.dart';

// Lists are sorted on the device rather than with orderBy, so that no
// composite Firestore index is needed for these simple queries.

class UserRepository extends FirestoreRepository<UserModel> {
  UserRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.users,
        fromMap: UserModel.fromMap,
        toMap: (user) => user.toMap(),
      );

  /// Saves a wholesaler's business details for the admin to review. Set
  /// [resubmitting] when sending them again after a rejection: it puts the
  /// account back to pending, the one status change the rules allow.
  Future<void> submitBusinessDetails(
    String uid, {
    required String businessName,
    required String? gstin,
    required String businessAddress,
    required String businessDocUrl,
    bool resubmitting = false,
  }) => collection.doc(uid).update({
    'businessName': businessName,
    'gstin': gstin,
    'businessAddress': businessAddress,
    'businessDocUrl': businessDocUrl,
    if (resubmitting)
      'wholesaleApprovalStatus': WholesaleApprovalStatus.pending.name,
  });

  Future<void> updateName(String uid, String name) =>
      collection.doc(uid).update({'name': name});

  Future<void> updateAddresses(String uid, List<AddressModel> addresses) =>
      collection.doc(uid).update({
        'addresses': [for (final address in addresses) address.toMap()],
      });
}

class ProductRepository extends FirestoreRepository<ProductModel> {
  ProductRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.products,
        fromMap: ProductModel.fromMap,
        toMap: (product) => product.toMap(),
      );

  Stream<List<ProductModel>> watchByCategory(String categoryId) =>
      watchQuery(collection.where('category', isEqualTo: categoryId))
          .map(_byName);

  Stream<List<ProductModel>> watchBySubCategory(String subCategoryId) =>
      watchQuery(collection.where('subCategory', isEqualTo: subCategoryId))
          .map(_byName);

  /// Products whose name has a word starting with each word of [query].
  ///
  /// The `onProductWrite` Cloud Function stores the prefixes of each
  /// product name's words as `keywords`; this looks the first word up
  /// there and narrows to the rest on the device.
  Future<List<ProductModel>> search(String query, {int limit = 60}) async {
    final words = searchWords(query);
    if (words.isEmpty) return const [];
    // Read untyped, because `keywords` is not part of ProductModel.
    final snapshot = await collection.firestore
        .collection(FirestoreCollections.products)
        .where('keywords', arrayContains: words.first)
        .limit(limit)
        .get();
    return _byName([
      for (final doc in snapshot.docs)
        if (words.every((doc.data()['keywords'] as List? ?? const []).contains))
          ProductModel.fromMap(doc.id, doc.data()),
    ]);
  }

  /// The products the admin has picked for "Best Deals" on Home.
  Stream<List<ProductModel>> watchFeatured() =>
      watchQuery(collection.where('isFeatured', isEqualTo: true)).map(_byName);

  static List<ProductModel> _byName(List<ProductModel> products) =>
      products..sort((a, b) => a.name.compareTo(b.name));

  DocumentReference<Map<String, dynamic>> _pricingDoc(String productId) =>
      collection.firestore
          .collection(FirestoreCollections.products)
          .doc(productId)
          .collection('private')
          .doc('pricing');

  /// Admin apps only: the raw pricing. Security rules deny this to
  /// every buyer, who must use `PriceResolverService` instead.
  Future<ProductPricingModel?> getPricing(String productId) async {
    final data = (await _pricingDoc(productId).get()).data();
    return data == null ? null : ProductPricingModel.fromMap(data);
  }

  /// Admin apps only.
  Future<void> setPricing(String productId, ProductPricingModel pricing) =>
      _pricingDoc(productId).set(pricing.toMap());
}

class CategoryRepository extends FirestoreRepository<CategoryModel> {
  CategoryRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.categories,
        fromMap: CategoryModel.fromMap,
        toMap: (category) => category.toMap(),
      );

  Stream<List<CategoryModel>> watchTopLevel() =>
      watchQuery(collection.where('parentId', isNull: true)).map(_byName);

  Stream<List<CategoryModel>> watchSubCategories(String parentId) =>
      watchQuery(collection.where('parentId', isEqualTo: parentId))
          .map(_byName);

  static List<CategoryModel> _byName(List<CategoryModel> categories) =>
      categories..sort((a, b) => a.name.compareTo(b.name));
}

class BannerRepository extends FirestoreRepository<BannerModel> {
  BannerRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.banners,
        fromMap: BannerModel.fromMap,
        toMap: (banner) => banner.toMap(),
      );

  /// The banners to show on Home, in display order.
  Stream<List<BannerModel>> watchActive() => watchQuery(
    collection.where('active', isEqualTo: true),
  ).map((banners) => banners..sort((a, b) => a.order.compareTo(b.order)));
}

/// Carts are keyed by user id: `carts/{userId}`.
class CartRepository extends FirestoreRepository<CartModel> {
  CartRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.carts,
        fromMap: CartModel.fromMap,
        toMap: (cart) => cart.toMap(),
      );
}

class OrderRepository extends FirestoreRepository<OrderModel> {
  OrderRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.orders,
        fromMap: OrderModel.fromMap,
        toMap: (order) => order.toMap(),
      );

  /// Places an order and returns its id.
  ///
  /// Only what the buyer chose is sent: product ids, quantities, where and
  /// when they want it. The `onOrderCreate` Cloud Function then prices the
  /// order, checks it, and turns its status from `placed` into `confirmed`
  /// or `cancelled`, so watch the order to learn the outcome. Payment is
  /// Cash on Delivery.
  Future<String> place({
    required String userId,
    required List<CartItem> items,
    required FulfilmentType fulfilmentType,
    AddressModel? address,
    String? pickupZoneId,
    OrderSlot? slot,
    String? couponCode,
  }) async {
    final document = await collection.firestore
        .collection(FirestoreCollections.orders)
        .add({
          'userId': userId,
          'items': [for (final item in items) item.toMap()],
          'status': OrderStatus.placed.name,
          'fulfilmentType': fulfilmentType.name,
          'address': ?address?.toMap(),
          'pickupZoneId': ?pickupZoneId,
          'slot': ?slot?.toMap(),
          'couponCode': ?couponCode,
          'paymentMethod': PaymentMethod.cod.name,
          'createdAt': FieldValue.serverTimestamp(),
        });
    return document.id;
  }

  /// Records the buyer's rating of a delivered order. Security rules allow
  /// this once per order, and only after delivery.
  Future<void> rate(
    String orderId, {
    required int stars,
    String comment = '',
  }) => collection.doc(orderId).update({
    'rating': {
      'stars': stars,
      'comment': comment,
      'ratedAt': FieldValue.serverTimestamp(),
    },
  });

  /// The code the buyer gives the delivery partner (or the pickup counter)
  /// to confirm the handover. Only the buyer can read it; null until the
  /// order is confirmed.
  Stream<String?> watchHandoverCode(String orderId) => collection.firestore
      .collection(FirestoreCollections.orders)
      .doc(orderId)
      .collection('private')
      .doc('delivery')
      .snapshots()
      .map((snapshot) => snapshot.data()?['otp'] as String?);

  /// A user's orders, newest first.
  Stream<List<OrderModel>> watchForUser(String userId) =>
      watchQuery(collection.where('userId', isEqualTo: userId)).map(
        (orders) => orders
          ..sort((a, b) {
            final aTime = a.createdAt ?? DateTime(0);
            final bTime = b.createdAt ?? DateTime(0);
            return bTime.compareTo(aTime);
          }),
      );
}

class PaymentRepository extends FirestoreRepository<PaymentModel> {
  PaymentRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.payments,
        fromMap: PaymentModel.fromMap,
        toMap: (payment) => payment.toMap(),
      );
}

class DeliveryPartnerRepository
    extends FirestoreRepository<DeliveryPartnerModel> {
  DeliveryPartnerRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.deliveryPartners,
        fromMap: DeliveryPartnerModel.fromMap,
        toMap: (partner) => partner.toMap(),
      );

  /// Saves a partner's KYC details for the admin to review. Set
  /// [resubmitting] when sending them again after a rejection: it puts the
  /// application back to pending, the one status change the rules allow.
  /// The rules refuse any of this once the partner is approved.
  Future<void> submitKyc(
    String partnerId, {
    required String name,
    required String vehicleType,
    required String? vehicleNumber,
    required String idProofUrl,
    required String? vehicleDocUrl,
    required PartnerBankDetails bank,
    bool resubmitting = false,
  }) => collection.doc(partnerId).update({
    'name': name,
    'vehicleType': vehicleType,
    'vehicleNumber': vehicleNumber,
    'kycDocs': {'idProofUrl': idProofUrl, 'vehicleDocUrl': vehicleDocUrl},
    'bank': bank.toMap(),
    if (resubmitting) 'kycStatus': KycStatus.pending.name,
  });

  /// Where the partner is, while on duty. Orders are offered to the
  /// partner nearest the store.
  Future<void> updateLocation(String partnerId, GeoPoint location) =>
      collection.doc(partnerId).update({'currentLocation': location});
}

class DeliveryRepository extends FirestoreRepository<DeliveryModel> {
  DeliveryRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.deliveries,
        fromMap: DeliveryModel.fromMap,
        toMap: (delivery) => delivery.toMap(),
      );

  /// Every delivery ever offered to a partner, newest first.
  Stream<List<DeliveryModel>> watchForPartner(String partnerId) =>
      watchQuery(collection.where('partnerId', isEqualTo: partnerId)).map(
        (deliveries) => deliveries
          ..sort((a, b) {
            final aTime = a.createdAt ?? DateTime(0);
            final bTime = b.createdAt ?? DateTime(0);
            return bTime.compareTo(aTime);
          }),
      );

  /// The delivery for an order, or null if no partner is assigned yet.
  Stream<DeliveryModel?> watchForOrder(String orderId) =>
      watchQuery(collection.where('orderId', isEqualTo: orderId).limit(1))
          .map((deliveries) => deliveries.isEmpty ? null : deliveries.first);

  /// The partner's position during a delivery; the buyer's tracking map
  /// follows it.
  Future<void> updateLocation(String deliveryId, GeoPoint location) =>
      collection.doc(deliveryId).update({'currentLocation': location});
}

/// A partner's payout requests. They are created by
/// `DeliveryService.requestWithdrawal`, never written from an app.
class WithdrawalRepository extends FirestoreRepository<WithdrawalModel> {
  WithdrawalRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.withdrawals,
        fromMap: WithdrawalModel.fromMap,
        toMap: (withdrawal) => withdrawal.toMap(),
      );

  /// A partner's requests, newest first.
  Stream<List<WithdrawalModel>> watchForPartner(String partnerId) =>
      watchQuery(collection.where('partnerId', isEqualTo: partnerId)).map(
        (withdrawals) => withdrawals
          ..sort((a, b) {
            final aTime = a.createdAt ?? DateTime(0);
            final bTime = b.createdAt ?? DateTime(0);
            return bTime.compareTo(aTime);
          }),
      );
}

class CouponRepository extends FirestoreRepository<CouponModel> {
  CouponRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.coupons,
        fromMap: CouponModel.fromMap,
        toMap: (coupon) => coupon.toMap(),
      );

  /// Every coupon, by code. Show a shopper only those for which
  /// `isAvailableAt(now)` is true.
  Stream<List<CouponModel>> watchAll() =>
      watchQuery(collection)
          .map((coupons) => coupons..sort((a, b) => a.code.compareTo(b.code)));

  /// Looks a coupon up by its code (stored upper-case).
  Future<CouponModel?> findByCode(String code) async {
    final snapshot = await collection
        .where('code', isEqualTo: code.trim().toUpperCase())
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : snapshot.docs.first.data();
  }
}

/// Admin-set configuration documents under `settings/`.
class SettingsRepository {
  SettingsRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  /// The search terms suggested on the search screen, set by the admin.
  Stream<List<String>> watchTrendingSearches() => _firestore
      .collection(FirestoreCollections.settings)
      .doc('search')
      .snapshots()
      .map(
        (snapshot) => (snapshot.data()?['trending'] as List? ?? const [])
            .whereType<String>()
            .toList(),
      );

  /// The number buyers can call for help, or null until the admin sets
  /// one in `settings/support`.
  Stream<String?> watchSupportPhone() => _firestore
      .collection(FirestoreCollections.settings)
      .doc('support')
      .snapshots()
      .map((snapshot) {
        final phone = snapshot.data()?['phone'];
        return phone is String && phone.trim().isNotEmpty ? phone.trim() : null;
      });

  /// Checkout fees and slot hours; defaults apply until an admin sets them.
  Stream<CheckoutSettings> watchCheckout() => _firestore
      .collection(FirestoreCollections.settings)
      .doc('checkout')
      .snapshots()
      .map((snapshot) => CheckoutSettings.fromMap(snapshot.data() ?? const {}));
}

/// Requests to be told when delivery reaches an area that is currently
/// outside every zone (the "Notify me" button on the Out of Service Area
/// screen). Buyers can only add a request; admins read them.
class LaunchInterestRepository {
  LaunchInterestRepository({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<void> register({
    required String userId,
    required String phone,
    required double lat,
    required double lng,
  }) => _firestore.collection(FirestoreCollections.launchInterest).add({
    'userId': userId,
    'phone': phone,
    'lat': lat,
    'lng': lng,
    'createdAt': FieldValue.serverTimestamp(),
  });
}

/// Zone documents, for the Admin apps' zone management screens. Buyer apps
/// check serviceability through `ServiceabilityService`, not by reading
/// zones.
class ZoneRepository extends FirestoreRepository<ZoneModel> {
  ZoneRepository({FirebaseFirestore? firestore})
    : super(
        firestore ?? FirebaseFirestore.instance,
        FirestoreCollections.zones,
        fromMap: ZoneModel.fromMap,
        toMap: (zone) => zone.toMap(),
      );

  Stream<List<ZoneModel>> watchAll() =>
      watchQuery(collection)
          .map((zones) => zones..sort((a, b) => a.name.compareTo(b.name)));
}
