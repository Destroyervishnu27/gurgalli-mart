import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:theMart_shared/the_mart_shared.dart';

enum SessionStatus {
  /// Working out who is signed in and where they want delivery.
  loading,

  /// Something failed while loading; the splash screen offers a retry.
  failed,
  signedOut,

  /// Signed in with a number whose account belongs to the other app (a
  /// wholesaler in the Customer App, or a customer in the Wholesaler App).
  wrongAccountType,

  /// Signed in, but with no delivery address inside an active zone yet.
  needsLocation,

  /// Signed in with a serviceable delivery address: the app is usable.
  ready,
}

/// Who is signed in and where they want delivery. The router listens to this
/// and sends the user to the right screen whenever [status] changes.
class SessionController extends ChangeNotifier {
  SessionController({
    required this._auth,
    required this._users,
    required this._serviceability,
    required this._accountType,
  });

  final AuthService _auth;
  final UserRepository _users;
  final ServiceabilityService _serviceability;

  /// The only account type this app serves.
  final AccountType _accountType;

  StreamSubscription<User?>? _authSubscription;
  int _loadGeneration = 0;
  bool _disposed = false;

  SessionStatus _status = SessionStatus.loading;
  SessionStatus get status => _status;

  UserModel? _user;
  UserModel? get user => _user;

  AddressModel? _deliveryAddress;

  /// The address orders are delivered to; set only while [status] is ready.
  AddressModel? get deliveryAddress => _deliveryAddress;

  /// Zone ids by location, from the server's serviceability answers.
  final Map<String, String> _zoneIds = {};

  static String _locationKey(double lat, double lng) => '$lat,$lng';

  /// The zone that serves [deliveryAddress]; its store is also where the
  /// shopper can collect a Pickup Point order.
  String? get deliveryZoneId {
    final address = _deliveryAddress;
    return address == null
        ? null
        : _zoneIds[_locationKey(address.lat, address.lng)];
  }

  void start() {
    _authSubscription ??= _auth.authStateChanges.listen(_load);
  }

  /// Reloads the session after a failure.
  Future<void> retry() => _load(_auth.currentUser);

  Future<void> signOut() => _auth.signOut();

  /// Sends the user back to the location screen to pick another address.
  void changeDeliveryAddress() {
    if (_status == SessionStatus.ready) _setStatus(SessionStatus.needsLocation);
  }

  /// Leaves the location screen without changing the address.
  void keepDeliveryAddress() {
    if (_status == SessionStatus.needsLocation && _deliveryAddress != null) {
      _setStatus(SessionStatus.ready);
    }
  }

  /// Asks the server whether a location is inside an active delivery zone.
  Future<bool> isServiceable({required double lat, required double lng}) async {
    final result = await _serviceability.check(lat: lat, lng: lng);
    final zoneId = result.zoneId;
    if (result.serviceable && zoneId != null) {
      _zoneIds[_locationKey(lat, lng)] = zoneId;
    } else {
      _zoneIds.remove(_locationKey(lat, lng));
    }
    return result.serviceable;
  }

  /// Saves the shopper's name.
  Future<void> updateName(String name) async {
    final user = _user;
    if (user == null) return;
    await _users.updateName(user.uid, name);
    _user = UserModel(
      uid: user.uid,
      phone: user.phone,
      name: name,
      accountType: user.accountType,
      wholesaleApprovalStatus: user.wholesaleApprovalStatus,
      businessDocUrl: user.businessDocUrl,
      addresses: user.addresses,
    );
    if (!_disposed) notifyListeners();
  }

  /// Makes [address] the delivery address and saves it first in the user's
  /// address list. Call only for an address the server said is serviceable;
  /// the server checks again when an order is placed.
  Future<void> setDeliveryAddress(AddressModel address) async {
    final user = _user;
    if (user == null) return;
    final addresses = [
      address,
      for (final saved in user.addresses)
        if (saved.id != address.id) saved,
    ];
    await _users.updateAddresses(user.uid, addresses);
    _user = UserModel(
      uid: user.uid,
      phone: user.phone,
      name: user.name,
      accountType: user.accountType,
      wholesaleApprovalStatus: user.wholesaleApprovalStatus,
      businessDocUrl: user.businessDocUrl,
      addresses: addresses,
    );
    _deliveryAddress = address;
    _setStatus(SessionStatus.ready);
  }

  Future<void> _load(User? firebaseUser) async {
    final generation = ++_loadGeneration;
    bool superseded() => _disposed || generation != _loadGeneration;

    if (firebaseUser == null) {
      _user = null;
      _deliveryAddress = null;
      _setStatus(SessionStatus.signedOut);
      return;
    }

    _setStatus(SessionStatus.loading);
    try {
      var profile = await _users.get(firebaseUser.uid);
      if (superseded()) return;

      if (profile == null) {
        // First sign-in from this app: the account takes this app's type,
        // and keeps it.
        profile = UserModel(
          uid: firebaseUser.uid,
          phone: firebaseUser.phoneNumber ?? '',
          accountType: _accountType,
        );
        await _users.set(profile.uid, profile);
        if (superseded()) return;
      }
      _user = profile;

      if (profile.accountType != _accountType) {
        _setStatus(SessionStatus.wrongAccountType);
        return;
      }

      // The most recently used address is first. Zones can change, so it is
      // checked again on every launch.
      final lastUsed = profile.addresses.isEmpty
          ? null
          : profile.addresses.first;
      final serviceable =
          lastUsed != null &&
          await isServiceable(lat: lastUsed.lat, lng: lastUsed.lng);
      if (superseded()) return;

      _deliveryAddress = serviceable ? lastUsed : null;
      _setStatus(
        serviceable ? SessionStatus.ready : SessionStatus.needsLocation,
      );
    } catch (error, stackTrace) {
      if (superseded()) return;
      debugPrint('Session load failed: $error\n$stackTrace');
      _setStatus(SessionStatus.failed);
    }
  }

  void _setStatus(SessionStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _authSubscription?.cancel();
    super.dispose();
  }
}
