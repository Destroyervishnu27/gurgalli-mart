import 'package:cloud_functions/cloud_functions.dart';

import '../models/model_utils.dart';
import 'firebase_config.dart';

/// A sentence to show the partner when a [DeliveryService] request fails:
/// the backend's own reason where it gave one, such as a wrong delivery
/// code, and a general message for network and server faults.
String deliveryErrorMessage(Object error) {
  const explained = {
    'invalid-argument',
    'failed-precondition',
    'not-found',
    'resource-exhausted',
  };
  if (error is FirebaseFunctionsException &&
      explained.contains(error.code) &&
      (error.message ?? '').isNotEmpty) {
    return error.message!;
  }
  return 'Something went wrong. Check your internet and try again.';
}

/// What a delivery partner's app asks the backend to do. Every step of a
/// delivery, the duty toggle, and withdrawals go through Cloud Functions,
/// so none of them can be faked by writing to Firestore.
///
/// A refused request throws a [FirebaseFunctionsException] whose `message`
/// is a sentence the partner can be shown.
class DeliveryService {
  DeliveryService({FirebaseFunctions? functions})
    : _functions =
          functions ?? FirebaseFunctions.instanceFor(region: functionsRegion);

  final FirebaseFunctions _functions;

  /// Goes on duty at the partner's current location. The backend refuses
  /// until an admin has approved the partner's documents.
  Future<void> goOnline({required double lat, required double lng}) =>
      _functions.httpsCallable('setPartnerOnline').call<Object?>({
        'online': true,
        'lat': lat,
        'lng': lng,
      });

  /// Goes off duty. An offer not yet answered is handed back.
  Future<void> goOffline() => _functions
      .httpsCallable('setPartnerOnline')
      .call<Object?>({'online': false});

  Future<void> accept(String deliveryId) => _update(deliveryId, 'accept');

  Future<void> reject(String deliveryId) => _update(deliveryId, 'reject');

  /// The order has been collected from the store.
  Future<void> markPickedUp(String deliveryId) =>
      _update(deliveryId, 'pickedUp');

  /// Completes the delivery with the 4-digit code the buyer reads out.
  Future<void> deliver(String deliveryId, {required String code}) =>
      _update(deliveryId, 'deliver', code: code);

  /// Asks for [amount] whole rupees of earnings to be paid out. Returns the
  /// balance that is left.
  Future<double> requestWithdrawal(int amount) async {
    final result = await _functions
        .httpsCallable('requestWithdrawal')
        .call<Object?>({'amount': amount});
    return toDouble(toStringMap(result.data)['balance']);
  }

  Future<void> _update(String deliveryId, String action, {String? code}) =>
      _functions.httpsCallable('updateDeliveryStatus').call<Object?>({
        'deliveryId': deliveryId,
        'action': action,
        'otp': ?code,
      });
}
