import 'package:flutter/foundation.dart';

import 'firebase_config.dart';
import 'notification_service.dart';

/// Registers this phone for an account's push notifications, and takes it
/// off again at sign-out. An interface so tests need no Firebase Messaging.
abstract class PushRegistrar {
  Future<void> register(String accountId);

  Future<void> unregister(String accountId);
}

/// The real registrar: asks for permission, then stores the device token on
/// the account's document, where the Cloud Functions look for it.
class FcmPushRegistrar implements PushRegistrar {
  /// [collection] is where the account lives: `users` for buyers,
  /// `deliveryPartners` for delivery partners.
  FcmPushRegistrar({this.collection = FirestoreCollections.users});

  final String collection;

  // Created on first use, so nothing touches Firebase Messaging until
  // someone has signed in.
  late final NotificationService _notifications = NotificationService();
  String? _token;

  @override
  Future<void> register(String accountId) async {
    try {
      if (!await _notifications.requestPermission()) return;
      final token = await _notifications.getToken();
      if (token == null) return;
      _token = token;
      await _notifications.saveToken(accountId, token, collection: collection);
    } catch (error) {
      // The apps update live while open, so a missing push is not fatal.
      debugPrint('Push registration failed: $error');
    }
  }

  @override
  Future<void> unregister(String accountId) async {
    final token = _token;
    if (token == null) return;
    try {
      await _notifications.removeToken(
        accountId,
        token,
        collection: collection,
      );
    } catch (error) {
      debugPrint('Push removal failed: $error');
    }
    _token = null;
  }
}
