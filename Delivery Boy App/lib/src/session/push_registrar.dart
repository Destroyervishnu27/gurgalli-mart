import 'package:flutter/foundation.dart';
import 'package:theMart_shared/the_mart_shared.dart';

/// Registers this phone for the partner's push notifications (new order
/// alerts), and takes it off again at sign-out. An interface so tests need
/// no Firebase Messaging.
abstract class PushRegistrar {
  Future<void> register(String partnerId);

  Future<void> unregister(String partnerId);
}

class FcmPushRegistrar implements PushRegistrar {
  // Created on first use, so nothing touches Firebase Messaging until a
  // partner has signed in.
  late final NotificationService _notifications = NotificationService();
  String? _token;

  @override
  Future<void> register(String partnerId) async {
    try {
      if (!await _notifications.requestPermission()) return;
      final token = await _notifications.getToken();
      if (token == null) return;
      _token = token;
      await _notifications.saveToken(
        partnerId,
        token,
        collection: FirestoreCollections.deliveryPartners,
      );
    } catch (error) {
      // Orders still arrive while the app is open, so this is not fatal.
      debugPrint('Push registration failed: $error');
    }
  }

  @override
  Future<void> unregister(String partnerId) async {
    final token = _token;
    if (token == null) return;
    try {
      await _notifications.removeToken(
        partnerId,
        token,
        collection: FirestoreCollections.deliveryPartners,
      );
    } catch (error) {
      debugPrint('Push removal failed: $error');
    }
    _token = null;
  }
}
