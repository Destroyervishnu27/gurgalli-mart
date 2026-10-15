import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import 'firebase_config.dart';

/// Firebase Cloud Messaging: permission, device token registration, and the
/// message streams the apps listen to.
class NotificationService {
  NotificationService({
    FirebaseMessaging? messaging,
    FirebaseFirestore? firestore,
  }) : _messaging = messaging ?? FirebaseMessaging.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseMessaging _messaging;
  final FirebaseFirestore _firestore;

  /// Asks the user for notification permission. Returns true if granted.
  Future<bool> requestPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  Future<String?> getToken() => _messaging.getToken();

  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;

  /// Stores this device's token in the `fcmTokens` array of
  /// `{collection}/{id}` so Cloud Functions can push to it. Use
  /// [FirestoreCollections.deliveryPartners] for the Delivery Boy app.
  Future<void> registerToken(
    String id, {
    String collection = FirestoreCollections.users,
  }) async {
    final token = await getToken();
    if (token == null) return;
    await saveToken(id, token, collection: collection);
  }

  Future<void> saveToken(
    String id,
    String token, {
    String collection = FirestoreCollections.users,
  }) => _firestore.collection(collection).doc(id).set({
    'fcmTokens': FieldValue.arrayUnion([token]),
  }, SetOptions(merge: true));

  /// Call before signing out so the device stops receiving that account's
  /// notifications.
  Future<void> removeToken(
    String id,
    String token, {
    String collection = FirestoreCollections.users,
  }) => _firestore.collection(collection).doc(id).set({
    'fcmTokens': FieldValue.arrayRemove([token]),
  }, SetOptions(merge: true));

  /// Messages received while the app is in the foreground.
  Stream<RemoteMessage> get onForegroundMessage => FirebaseMessaging.onMessage;

  /// Fires when the user taps a notification while the app is in the
  /// background.
  Stream<RemoteMessage> get onMessageOpenedApp =>
      FirebaseMessaging.onMessageOpenedApp;

  /// The notification that launched the app from a terminated state, if any.
  Future<RemoteMessage?> getInitialMessage() => _messaging.getInitialMessage();
}
