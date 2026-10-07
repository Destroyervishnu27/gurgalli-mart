/// Region the Cloud Functions are deployed to (Mumbai). Must match
/// `setGlobalOptions` in `firebase/functions/src/index.ts`.
const String functionsRegion = 'asia-south1';

/// Firestore collection names, per the data model in the Requirements
/// document (section 12).
abstract final class FirestoreCollections {
  static const String users = 'users';
  static const String products = 'products';
  static const String categories = 'categories';
  static const String carts = 'carts';
  static const String orders = 'orders';
  static const String payments = 'payments';
  static const String deliveryPartners = 'deliveryPartners';
  static const String deliveries = 'deliveries';
  static const String withdrawals = 'withdrawals';
  static const String coupons = 'coupons';
  static const String zones = 'zones';
  static const String launchInterest = 'launchInterest';
  static const String banners = 'banners';
  static const String settings = 'settings';
}
