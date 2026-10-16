import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

void main() {
  final placedAt = DateTime.utc(2026, 10, 5, 9, 30);

  final addressMap = <String, dynamic>{
    'id': 'addr1',
    'label': 'Home',
    'line1': '12 Shanti Path',
    'line2': 'Malviya Nagar',
    'landmark': 'Near City Park',
    'city': 'Jaipur',
    'pincode': '302017',
    'lat': 26.8549,
    'lng': 75.8243,
  };

  group('AddressModel', () {
    test('round-trips through a map', () {
      expect(AddressModel.fromMap(addressMap).toMap(), addressMap);
    });

    test('reads whole-number coordinates stored as int', () {
      final address = AddressModel.fromMap({
        ...addressMap,
        'lat': 26,
        'lng': 75,
      });
      expect(address.lat, 26.0);
      expect(address.lng, 75.0);
    });
  });

  group('UserModel', () {
    test('round-trips a wholesaler through a map', () {
      final map = <String, dynamic>{
        'phone': '+919876543210',
        'name': 'Sharma Kirana Store',
        'accountType': 'wholesaler',
        'wholesaleApprovalStatus': 'pending',
        'businessName': 'Sharma Kirana Store',
        'gstin': '08ABCDE1234F1Z5',
        'businessAddress': '12 Shanti Path, Jaipur',
        'businessDocUrl': 'https://example.com/doc.pdf',
        'addresses': [addressMap],
      };
      final user = UserModel.fromMap('uid1', map);

      expect(user.uid, 'uid1');
      expect(user.accountType, AccountType.wholesaler);
      expect(user.wholesaleApprovalStatus, WholesaleApprovalStatus.pending);
      expect(user.addresses.single.city, 'Jaipur');
      expect(user.hasBusinessDetails, isTrue);
      expect(user.toMap(), map);
    });

    test('a retail customer has no approval status', () {
      final user = UserModel.fromMap('uid2', {
        'phone': '+919876543210',
        'accountType': 'customer',
      });

      expect(user.accountType, AccountType.customer);
      expect(user.wholesaleApprovalStatus, isNull);
      expect(user.name, '');
      expect(user.addresses, isEmpty);
      expect(user.isApprovedWholesaler, isFalse);
    });

    test('business details are incomplete until the name, address, and '
        'document are all there', () {
      UserModel wholesaler(Map<String, dynamic> details) =>
          UserModel.fromMap('uid4', {
            'phone': '+919876543210',
            'accountType': 'wholesaler',
            'wholesaleApprovalStatus': 'pending',
            ...details,
          });

      expect(wholesaler({}).hasBusinessDetails, isFalse);
      expect(
        wholesaler({
          'businessName': 'Sharma Kirana',
          'businessAddress': 'Jaipur',
        }).hasBusinessDetails,
        isFalse,
      );
      expect(
        wholesaler({
          'businessName': 'Sharma Kirana',
          'businessAddress': 'Jaipur',
          'businessDocUrl': 'https://example.com/doc.pdf',
        }).hasBusinessDetails,
        isTrue,
      );
    });

    test('reads the admin\'s rejection reason, but never writes it', () {
      final user = UserModel.fromMap('uid5', {
        'phone': '+919876543210',
        'accountType': 'wholesaler',
        'wholesaleApprovalStatus': 'rejected',
        'wholesaleReview': {'reason': 'Licence photo is unreadable'},
      });

      expect(user.rejectionReason, 'Licence photo is unreadable');
      expect(user.toMap().containsKey('wholesaleReview'), isFalse);
      expect(user.toMap().containsKey('rejectionReason'), isFalse);
    });

    test('copyWith changes only what it is given', () {
      final user = UserModel.fromMap('uid6', {
        'phone': '+919876543210',
        'name': 'Sharma',
        'accountType': 'wholesaler',
        'wholesaleApprovalStatus': 'pending',
        'businessName': 'Sharma Kirana',
        'addresses': [addressMap],
      });
      final renamed = user.copyWith(name: 'R. Sharma');

      expect(renamed.name, 'R. Sharma');
      expect(renamed.uid, 'uid6');
      expect(renamed.accountType, AccountType.wholesaler);
      expect(renamed.wholesaleApprovalStatus, WholesaleApprovalStatus.pending);
      expect(renamed.businessName, 'Sharma Kirana');
      expect(renamed.addresses.single.city, 'Jaipur');
    });

    test('only an approved wholesaler counts as approved', () {
      UserModel wholesaler(String status) => UserModel.fromMap('uid3', {
        'phone': '+919876543210',
        'accountType': 'wholesaler',
        'wholesaleApprovalStatus': status,
      });

      expect(wholesaler('pending').isApprovedWholesaler, isFalse);
      expect(wholesaler('rejected').isApprovedWholesaler, isFalse);
      expect(wholesaler('approved').isApprovedWholesaler, isTrue);
    });
  });

  group('ProductModel', () {
    final map = <String, dynamic>{
      'name': 'Aashirvaad Whole Wheat Atta',
      'description': 'Stone-ground whole wheat flour.',
      'images': ['https://example.com/atta.png'],
      'category': 'grocery',
      'subCategory': 'atta',
      'packSize': '5 kg',
      'stock': 40,
      'reorderLevel': 10,
      'isFeatured': true,
    };

    test('round-trips through a map', () {
      final product = ProductModel.fromMap('p1', map);

      expect(product.id, 'p1');
      expect(product.primaryImage, 'https://example.com/atta.png');
      expect(product.inStock, isTrue);
      expect(product.toMap(), map);
    });

    test('carries no price fields, even if the document has them', () {
      final product = ProductModel.fromMap('p1', {
        ...map,
        'mrp': 250,
        'customerPrice': 230,
        'wholesalePrice': 200,
      });

      expect(product.toMap(), map);
    });

    test('falls back to safe defaults for missing optional fields', () {
      final product = ProductModel.fromMap('p2', {
        'name': 'Salt',
        'category': 'grocery',
      });

      expect(product.images, isEmpty);
      expect(product.primaryImage, isNull);
      expect(product.subCategory, isNull);
      expect(product.inStock, isFalse);
      expect(product.isFeatured, isFalse);
    });
  });

  group('ProductModel stock alerts', () {
    ProductModel withStock(int stock, int reorderLevel) =>
        ProductModel.fromMap('p1', {
          'name': 'Atta',
          'category': 'grocery',
          'stock': stock,
          'reorderLevel': reorderLevel,
        });

    test('is low once stock falls to the reorder level', () {
      expect(withStock(11, 10).isLowStock, isFalse);
      expect(withStock(10, 10).isLowStock, isTrue);
      expect(withStock(1, 10).isLowStock, isTrue);
    });

    test('out of stock is not "low", and no level means no alert', () {
      expect(withStock(0, 10).isLowStock, isFalse);
      expect(withStock(0, 10).inStock, isFalse);
      expect(withStock(3, 0).isLowStock, isFalse);
    });

    test('keeps the reorder level through a map', () {
      expect(withStock(40, 12).toMap()['reorderLevel'], 12);
      expect(ProductModel.fromMap('p1', const {}).reorderLevel, 0);
    });
  });

  group('ProductPricingModel', () {
    final map = <String, dynamic>{
      'purchasePrice': 160.0,
      'mrp': 250.0,
      'discountType': 'fixed',
      'discountValue': 20.0,
      'wholesalePrice': 180.0,
      'wholesaleMinQty': 12,
    };

    test('round-trips through a map', () {
      final pricing = ProductPricingModel.fromMap(map);

      expect(pricing.purchasePrice, 160.0);
      expect(pricing.discountType, DiscountType.fixed);
      expect(pricing.wholesaleMinQty, 12);
      expect(pricing.toMap(), map);
    });

    test('reads prices stored as int', () {
      final pricing = ProductPricingModel.fromMap({
        ...map,
        'mrp': 250,
        'wholesalePrice': 180,
      });

      expect(pricing.mrp, 250.0);
      expect(pricing.wholesalePrice, 180.0);
    });

    test('defaults to no discount and no minimum quantity', () {
      final pricing = ProductPricingModel.fromMap({
        'mrp': 20,
        'wholesalePrice': 18,
      });

      expect(pricing.purchasePrice, 0);
      expect(pricing.discountType, DiscountType.percent);
      expect(pricing.discountValue, 0);
      expect(pricing.wholesaleMinQty, 0);
    });
  });

  group('ResolvedPrice', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'mrp': 250.0,
        'finalPrice': 180.0,
        'minQty': 12,
      };
      expect(ResolvedPrice.fromMap(map).toMap(), map);
    });

    test('parses a callable result with int amounts and no minQty', () {
      final price = ResolvedPrice.fromMap({'mrp': 250, 'finalPrice': 212});

      expect(price.mrp, 250.0);
      expect(price.finalPrice, 212.0);
      expect(price.minQty, isNull);
      expect(price.hasDiscount, isTrue);
    });

    test('has no discount when the final price equals the MRP', () {
      const price = ResolvedPrice(mrp: 20, finalPrice: 20);
      expect(price.hasDiscount, isFalse);
    });
  });

  group('CategoryModel', () {
    test('round-trips a sub-category through a map', () {
      final map = <String, dynamic>{
        'name': 'Atta & Flours',
        'parentId': 'grocery',
        'bannerImage': 'https://example.com/atta-banner.png',
      };
      final category = CategoryModel.fromMap('atta', map);

      expect(category.isTopLevel, isFalse);
      expect(category.toMap(), map);
    });

    test('a category without a parent is top-level', () {
      final category = CategoryModel.fromMap('grocery', {
        'name': 'Grocery & Staples',
        'parentId': null,
      });
      expect(category.isTopLevel, isTrue);
    });
  });

  group('BannerModel', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'title': 'Groceries in minutes',
        'subtitle': 'Delivered fast from your nearest store',
        'imageUrl': 'https://example.com/banner.png',
        'order': 2,
        'active': true,
      };
      expect(BannerModel.fromMap('b1', map).toMap(), map);
    });

    test('a banner with no active flag is not shown', () {
      final banner = BannerModel.fromMap('b2', {'title': 'Draft'});

      expect(banner.active, isFalse);
      expect(banner.subtitle, isNull);
      expect(banner.order, 0);
    });
  });

  group('CartModel', () {
    final map = <String, dynamic>{
      'items': [
        {'productId': 'p1', 'qty': 2},
        {'productId': 'p2', 'qty': 1},
      ],
      'updatedAt': Timestamp.fromDate(placedAt),
    };

    test('round-trips through a map', () {
      final cart = CartModel.fromMap('uid1', map);

      expect(cart.userId, 'uid1');
      expect(cart.totalQuantity, 3);
      expect(cart.quantityOf('p1'), 2);
      expect(cart.quantityOf('missing'), 0);
      expect(cart.toMap(), map);
    });

    test('an empty document is an empty cart', () {
      final cart = CartModel.fromMap('uid1', const {});
      expect(cart.isEmpty, isTrue);
      expect(cart.totalQuantity, 0);
    });

    test('withQuantity adds, updates, and removes items', () {
      final cart = CartModel.fromMap('uid1', map);

      final added = cart.withQuantity('p3', 5, now: placedAt);
      expect(added.quantityOf('p3'), 5);
      expect(added.items, hasLength(3));

      final updated = cart.withQuantity('p1', 7, now: placedAt);
      expect(updated.quantityOf('p1'), 7);
      expect(updated.items, hasLength(2));

      final removed = cart.withQuantity('p1', 0, now: placedAt);
      expect(removed.quantityOf('p1'), 0);
      expect(removed.items, hasLength(1));

      expect(cart.quantityOf('p1'), 2, reason: 'the original is unchanged');
    });

    test('changing a quantity keeps the item in its place', () {
      final cart = CartModel.fromMap('uid1', map);
      final order = cart.items.map((item) => item.productId).toList();

      final more = cart.withQuantity(order.first, 9, now: placedAt);
      expect(more.items.map((item) => item.productId), order);

      final added = cart.withQuantity('p3', 1, now: placedAt);
      expect(added.items.last.productId, 'p3', reason: 'a new item goes last');
    });
  });

  group('OrderModel', () {
    final map = <String, dynamic>{
      'userId': 'uid1',
      'accountTypeAtOrder': 'wholesaler',
      'items': [
        {
          'productId': 'p1',
          'name': 'Aashirvaad Whole Wheat Atta',
          'image': 'https://example.com/atta.png',
          'qty': 12,
          'mrp': 250.0,
          'unitPrice': 180.0,
        },
      ],
      'status': 'outForDelivery',
      'fulfilmentType': 'homeDelivery',
      'address': addressMap,
      'pickupZoneId': null,
      'slot': {
        'start': Timestamp.fromDate(DateTime.utc(2026, 10, 5, 10, 30)),
        'end': Timestamp.fromDate(DateTime.utc(2026, 10, 5, 12, 30)),
      },
      'zoneId': 'z1',
      'storeId': 'store1',
      'paymentMethod': 'cod',
      'paymentId': 'pay1',
      'couponCode': 'WELCOME50',
      'deliveryPartnerId': 'dp1',
      'deliveryId': 'd1',
      'cancelReason': null,
      'cancelMessage': null,
      'rating': {
        'stars': 4,
        'comment': 'Quick delivery',
        'ratedAt': Timestamp.fromDate(DateTime.utc(2026, 10, 5, 13)),
      },
      'totals': {
        'itemTotal': 2160.0,
        'deliveryFee': 30.0,
        'handlingFee': 5.0,
        'taxes': 0.0,
        'discount': 50.0,
        'grandTotal': 2145.0,
      },
      'createdAt': Timestamp.fromDate(placedAt),
    };

    test('round-trips through a map', () {
      final order = OrderModel.fromMap('o1', map);

      expect(order.id, 'o1');
      expect(order.accountTypeAtOrder, AccountType.wholesaler);
      expect(order.status, OrderStatus.outForDelivery);
      expect(order.items.single.qty, 12);
      expect(order.totals.grandTotal, 2145.0);
      expect(order.address?.city, 'Jaipur');
      expect(order.paymentMethod, PaymentMethod.cod);
      expect(order.slot!.end.difference(order.slot!.start).inHours, 2);
      expect(order.createdAt!.isAtSameMomentAs(placedAt), isTrue);
      expect(order.toMap(), map);
    });

    test('a pickup order has no address', () {
      final order = OrderModel.fromMap('o2', {
        ...map,
        'fulfilmentType': 'pickupPoint',
        'address': null,
      });

      expect(order.fulfilmentType, FulfilmentType.pickupPoint);
      expect(order.address, isNull);
    });

    test('an order is unrated until the buyer rates it', () {
      final order = OrderModel.fromMap('o4', {...map, 'rating': null});

      expect(order.rating, isNull);
      expect(OrderModel.fromMap('o1', map).rating!.stars, 4);
    });

    test('an order with no slot is wanted as soon as possible', () {
      final order = OrderModel.fromMap('o3', {...map, 'slot': null});

      expect(order.slot, isNull);
      expect(order.toMap()['slot'], isNull);
    });

    test('isActive is false once delivered, cancelled, or refunded', () {
      OrderModel withStatus(String status) =>
          OrderModel.fromMap('o1', {...map, 'status': status});

      expect(withStatus('placed').isActive, isTrue);
      expect(withStatus('outForDelivery').isActive, isTrue);
      expect(withStatus('delivered').isActive, isFalse);
      expect(withStatus('cancelled').isActive, isFalse);
      expect(withStatus('refunded').isActive, isFalse);
    });
  });

  group('PaymentModel', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'orderId': 'o1',
        'provider': 'razorpay',
        'status': 'success',
        'method': 'upi',
        'amount': 2145.0,
      };
      final payment = PaymentModel.fromMap('pay1', map);

      expect(payment.status, PaymentStatus.success);
      expect(payment.method, PaymentMethod.upi);
      expect(payment.toMap(), map);
    });
  });

  group('DeliveryPartnerModel', () {
    final profile = <String, dynamic>{
      'name': 'Ravi Kumar',
      'phone': '+919812345678',
      'kycStatus': 'approved',
      'vehicleType': 'bike',
      'vehicleNumber': 'RJ14 AB 1234',
      'kycDocs': {
        'idProofUrl': 'https://example.com/id.jpg',
        'vehicleDocUrl': 'https://example.com/licence.jpg',
      },
      'bank': {
        'accountHolder': 'Ravi Kumar',
        'accountNumber': '123456789012',
        'ifsc': 'SBIN0001234',
      },
    };

    test('round-trips the profile a partner may write', () {
      final partner = DeliveryPartnerModel.fromMap('dp1', profile);

      expect(partner.kycStatus, KycStatus.approved);
      expect(partner.isApproved, isTrue);
      expect(partner.hasKycDetails, isTrue);
      expect(partner.bank!.maskedAccountNumber, '••••••••9012');
      expect(partner.toMap(), profile);
    });

    test('reads the fields the backend keeps, and never writes them', () {
      final partner = DeliveryPartnerModel.fromMap('dp1', {
        ...profile,
        'isOnline': true,
        'currentLocation': const GeoPoint(26.85, 75.82),
        'activeDeliveryId': 'd1',
        'balance': 840,
        'cashInHand': 1250.5,
        'deliveredCount': 12,
        'rejectionReason': 'Photo is blurred',
      });

      expect(partner.isOnline, isTrue);
      expect(partner.currentLocation?.latitude, 26.85);
      expect(partner.activeDeliveryId, 'd1');
      expect(partner.balance, 840.0);
      expect(partner.cashInHand, 1250.5);
      expect(partner.deliveredCount, 12);
      expect(partner.rejectionReason, 'Photo is blurred');
      expect(partner.toMap(), profile);
    });

    test('a new partner is pending, off duty, and has sent nothing in', () {
      final partner = DeliveryPartnerModel.fromMap('dp2', {
        'name': '',
        'phone': '+919812345678',
      });

      expect(partner.kycStatus, KycStatus.pending);
      expect(partner.isOnline, isFalse);
      expect(partner.currentLocation, isNull);
      expect(partner.bank, isNull);
      expect(partner.balance, 0);
      expect(partner.hasKycDetails, isFalse);
    });

    test('KYC is incomplete without an identity proof or bank details', () {
      final partner = DeliveryPartnerModel.fromMap('dp1', profile);
      final noProof = DeliveryPartnerModel.fromMap('dp1', {
        ...profile,
        'kycDocs': {'idProofUrl': null},
      });
      final halfBank = DeliveryPartnerModel.fromMap('dp1', {
        ...profile,
        'bank': {
          'accountHolder': 'Ravi Kumar',
          'accountNumber': '',
          'ifsc': '',
        },
      });

      expect(noProof.hasKycDetails, isFalse);
      expect(halfBank.hasKycDetails, isFalse);
      expect(
        partner.copyWith(kycStatus: KycStatus.rejected).hasKycDetails,
        isTrue,
      );
    });
  });

  group('DeliveryModel', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'orderId': 'o1',
        'partnerId': 'dp1',
        'userId': 'uid1',
        'partnerName': 'Ravi Kumar',
        'partnerPhone': '+919812345678',
        'status': 'delivered',
        'earning': 38.0,
        'distanceKm': 2.6,
        'cashToCollect': 421.0,
        'itemCount': 3,
        'storeName': 'Mahesh Nagar',
        'storeAddress': '92, 80 Feet Rd',
        'storeLat': 26.88,
        'storeLng': 75.78,
        'dropAddress': '12 Shanti Path, Jaipur, 302017',
        'dropLat': 26.85,
        'dropLng': 75.82,
        'customerName': 'Asha',
        'customerPhone': '+919876543210',
        'currentLocation': const GeoPoint(26.85, 75.82),
        'createdAt': Timestamp.fromDate(placedAt),
        'deliveredAt': Timestamp.fromDate(placedAt),
      };
      final delivery = DeliveryModel.fromMap('d1', map);

      expect(delivery.status, DeliveryStatus.delivered);
      expect(delivery.isOpen, isFalse);
      expect(delivery.storeLocation?.latitude, 26.88);
      expect(delivery.dropLocation?.longitude, 75.82);
      expect(delivery.deliveredAt!.isAtSameMomentAs(placedAt), isTrue);
      expect(delivery.toMap(), map);
    });

    test('a new offer is open, with no location or delivery time', () {
      final delivery = DeliveryModel.fromMap('d2', {
        'orderId': 'o1',
        'partnerId': 'dp1',
        'userId': 'uid1',
        'earning': 35,
        'cashToCollect': 455,
      });

      expect(delivery.status, DeliveryStatus.assigned);
      expect(delivery.isOpen, isTrue);
      expect(delivery.earning, 35.0);
      expect(delivery.cashToCollect, 455.0);
      expect(delivery.currentLocation, isNull);
      expect(delivery.dropLocation, isNull);
      expect(delivery.deliveredAt, isNull);
    });

    test('a rejected or cancelled delivery is no longer open', () {
      for (final status in ['rejected', 'cancelled', 'delivered']) {
        final delivery = DeliveryModel.fromMap('d3', {'status': status});
        expect(delivery.isOpen, isFalse, reason: status);
      }
    });
  });

  group('WithdrawalModel', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'partnerId': 'dp1',
        'amount': 300.0,
        'status': 'paid',
        'createdAt': Timestamp.fromDate(placedAt),
      };
      final withdrawal = WithdrawalModel.fromMap('w1', map);

      expect(withdrawal.status, WithdrawalStatus.paid);
      expect(withdrawal.toMap(), map);
    });

    test('starts out requested', () {
      final withdrawal = WithdrawalModel.fromMap('w2', {
        'partnerId': 'dp1',
        'amount': 300,
      });

      expect(withdrawal.status, WithdrawalStatus.requested);
      expect(withdrawal.amount, 300.0);
    });
  });

  group('distanceKm', () {
    test('is zero between a point and itself', () {
      expect(distanceKm(26.88, 75.78, 26.88, 75.78), 0);
    });

    test('measures a degree of latitude as about 111 km', () {
      expect(distanceKm(26, 75.78, 27, 75.78), closeTo(111.19, 0.05));
    });
  });

  group('CouponModel', () {
    final map = <String, dynamic>{
      'code': 'WELCOME50',
      'description': '₹50 off orders above ₹300',
      'type': 'fixed',
      'value': 50.0,
      'minOrderValue': 300.0,
      'validFrom': Timestamp.fromDate(DateTime.utc(2026, 10, 1)),
      'validTo': Timestamp.fromDate(DateTime.utc(2026, 10, 31)),
      'usageLimit': 1000,
      'usedCount': 12,
      'active': true,
    };
    final midMonth = DateTime.utc(2026, 10, 15);

    test('round-trips through a map', () {
      final coupon = CouponModel.fromMap('c1', map);

      expect(coupon.type, DiscountType.fixed);
      expect(coupon.toMap(), map);
    });

    test('isValidAt respects the validity window, inclusive of both ends', () {
      final coupon = CouponModel.fromMap('c1', map);

      expect(coupon.isValidAt(DateTime.utc(2026, 9, 30)), isFalse);
      expect(coupon.isValidAt(DateTime.utc(2026, 10, 1)), isTrue);
      expect(coupon.isValidAt(midMonth), isTrue);
      expect(coupon.isValidAt(DateTime.utc(2026, 10, 31)), isTrue);
      expect(coupon.isValidAt(DateTime.utc(2026, 11, 1)), isFalse);
    });

    test('a bare coupon is always valid, unlimited, and switched on', () {
      final coupon = CouponModel.fromMap('c2', {
        'code': 'ALWAYS',
        'type': 'percent',
        'value': 5,
      });

      expect(coupon.isValidAt(DateTime.utc(2030)), isTrue);
      expect(coupon.isAvailableAt(DateTime.utc(2030)), isTrue);
      expect(coupon.minOrderValue, 0);
      expect(coupon.usedCount, 0);
    });

    test('is not offered when switched off, out of date, or used up', () {
      CouponModel coupon(Map<String, dynamic> changes) =>
          CouponModel.fromMap('c1', {...map, ...changes});

      expect(coupon({}).isAvailableAt(midMonth), isTrue);
      expect(coupon({'active': false}).isAvailableAt(midMonth), isFalse);
      expect(coupon({}).isAvailableAt(DateTime.utc(2026, 11, 2)), isFalse);
      expect(coupon({'usedCount': 1000}).isAvailableAt(midMonth), isFalse);
      expect(coupon({'usedCount': 999}).isAvailableAt(midMonth), isTrue);
    });

    test('previews a fixed discount only from the minimum order value', () {
      final coupon = CouponModel.fromMap('c1', map);

      expect(coupon.previewDiscount(299), 0);
      expect(coupon.previewDiscount(300), 50);
      expect(coupon.previewDiscount(477), 50);
    });

    test('previews a percentage discount, never more than the items', () {
      const tenPercent = CouponModel(
        id: 'c3',
        code: 'SAVE10',
        type: DiscountType.percent,
        value: 10,
      );
      const huge = CouponModel(
        id: 'c4',
        code: 'HUGE',
        type: DiscountType.fixed,
        value: 5000,
      );

      expect(tenPercent.previewDiscount(425), 42.5);
      expect(huge.previewDiscount(212.5), 212.5);
    });
  });

  group('ZoneModel', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'name': 'Malviya Nagar Zone',
        'storeId': 'store1',
        'storeAddress': '92, 80 Feet Rd, Mahesh Nagar, Jaipur',
        'centerLat': 26.8549,
        'centerLng': 75.8243,
        'radiusKm': 3.0,
        'active': true,
      };
      expect(ZoneModel.fromMap('z1', map).toMap(), map);
    });

    test('a zone with no active flag is treated as inactive', () {
      final zone = ZoneModel.fromMap('z2', {
        'name': 'Draft Zone',
        'storeId': 'store1',
        'centerLat': 26.85,
        'centerLng': 75.82,
        'radiusKm': 3,
      });

      expect(zone.active, isFalse);
      expect(zone.radiusKm, 3.0);
    });
  });

  group('CheckoutSettings', () {
    test('round-trips through a map', () {
      final map = <String, dynamic>{
        'deliveryFee': 20.0,
        'handlingFee': 5.0,
        'slotStartHour': 9,
        'slotEndHour': 21,
        'slotHours': 3,
        'banner': 'Minimum 7% off MRP, every day',
      };
      expect(CheckoutSettings.fromMap(map).toMap(), map);
    });

    test('an unset document means no fees and default slot hours', () {
      final settings = CheckoutSettings.fromMap(const {});

      expect(settings.deliveryFee, 0);
      expect(settings.handlingFee, 0);
      expect(settings.slotStartHour, 8);
      expect(settings.slotEndHour, 22);
      expect(settings.slotHours, 2);
      expect(settings.banner, isNull);
    });
  });

  group('ServiceabilityResult', () {
    test('round-trips a serviceable result through a map', () {
      final map = <String, dynamic>{
        'serviceable': true,
        'zoneId': 'z1',
        'storeId': 'store1',
      };
      expect(ServiceabilityResult.fromMap(map).toMap(), map);
    });

    test('an empty response is not serviceable', () {
      final result = ServiceabilityResult.fromMap(const {});

      expect(result.serviceable, isFalse);
      expect(result.zoneId, isNull);
    });
  });
}
