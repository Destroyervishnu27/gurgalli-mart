import 'package:cloud_functions/cloud_functions.dart';

import 'firebase_config.dart';

/// A sentence to show an admin when an [AdminService] request fails: the
/// backend's own reason where it gave one, and a general message for
/// network and server faults.
String adminErrorMessage(Object error) {
  const explained = {
    'invalid-argument',
    'failed-precondition',
    'not-found',
    'permission-denied',
    'unimplemented',
  };
  if (error is FirebaseFunctionsException &&
      explained.contains(error.code) &&
      (error.message ?? '').isNotEmpty) {
    return error.message!;
  }
  return 'Something went wrong. Check your internet and try again.';
}

/// The decisions only an admin can make, each one a Cloud Function that
/// checks the caller's admin claim. A refused request throws a
/// [FirebaseFunctionsException]; show it with [adminErrorMessage].
class AdminService {
  AdminService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: functionsRegion);

  final FirebaseFunctions _functions;

  /// Approves a wholesaler, or rejects them with a [reason] they are shown.
  Future<void> reviewWholesaler(
    String uid, {
    required bool approve,
    String? reason,
  }) => _functions.httpsCallable('approveWholesaler').call<Object?>({
    'uid': uid,
    'decision': approve ? 'approved' : 'rejected',
    'reason': ?reason,
  });

  /// Approves a delivery partner's KYC, or rejects it with a [reason] they
  /// are shown. A reason is required to reject.
  Future<void> reviewDeliveryPartner(
    String partnerId, {
    required bool approve,
    String? reason,
  }) => _functions.httpsCallable('approveDeliveryPartner').call<Object?>({
    'partnerId': partnerId,
    'decision': approve ? 'approved' : 'rejected',
    'reason': ?reason,
  });

  /// Gives an order to a delivery partner, or moves it to another one
  /// before it has left the store.
  Future<void> assignDelivery({
    required String orderId,
    required String partnerId,
  }) => _functions.httpsCallable('assignDelivery').call<Object?>({
    'orderId': orderId,
    'partnerId': partnerId,
  });

  /// Cancels an order that has not been delivered. The stock goes back and
  /// the buyer is told the [reason].
  Future<void> cancelOrder(String orderId, {required String reason}) =>
      _functions.httpsCallable('cancelOrder').call<Object?>({
        'orderId': orderId,
        'reason': reason,
      });

  /// Hands a Pickup Point order over at the counter, for the 4-digit
  /// [code] the buyer shows from their app.
  Future<void> completePickup(String orderId, {required String code}) =>
      _functions.httpsCallable('completePickup').call<Object?>({
        'orderId': orderId,
        'otp': code,
      });

  /// Refunds an order, in full unless an [amount] is given.
  Future<void> refundOrder(
    String orderId, {
    required String reason,
    double? amount,
  }) => _functions.httpsCallable('processRefund').call<Object?>({
    'orderId': orderId,
    'reason': reason,
    'amount': ?amount,
  });
}
