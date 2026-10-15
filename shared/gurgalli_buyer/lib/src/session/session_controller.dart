import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

enum SessionStatus {
  /// Working out who is signed in and where they want delivery.
  loading,

  /// Something failed while loading; the splash screen offers a retry.
  failed,
  signedOut,

  /// Signed in with a number whose account belongs to the other app (a
  /// wholesaler in the Customer App, or a customer in the Wholesaler App).
  wrongAccountType,

  /// Wholesaler App only: the business details and document have not been
  /// sent in yet, or are being sent again after a rejection.
  needsBusinessDetails,

  /// Wholesaler App only: the details are in and the admin has not approved
  /// them (still under review, or rejected). No prices or ordering until
  /// then.
  awaitingApproval,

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
    required this._push,
  });

  final AuthService _auth;
  final UserRepository _users;
  final ServiceabilityService _serviceability;

  /// The only account type this app serves.
  final AccountType _accountType;
  final PushRegistrar _push;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<UserModel?>? _approvalSubscription;
  int _loadGeneration = 0;
  bool _disposed = false;
  bool _editingBusinessDetails = false;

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

  /// Signs out, taking this phone off the account's order updates first.
  Future<void> signOut() async {
    final user = _user;
    if (user != null) await _push.unregister(user.uid);
    await _auth.signOut();
  }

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
    _user = user.copyWith(name: name);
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
    _user = user.copyWith(addresses: addresses);
    _deliveryAddress = address;
    _setStatus(SessionStatus.ready);
  }

  /// Wholesaler App: sends the business details and the uploaded document's
  /// URL for the admin to review. After a rejection this puts the account
  /// back under review.
  Future<void> submitBusinessDetails({
    required String businessName,
    required String? gstin,
    required String businessAddress,
    required String businessDocUrl,
  }) async {
    final user = _user;
    if (user == null) return;
    final resubmitting =
        user.wholesaleApprovalStatus == WholesaleApprovalStatus.rejected;
    await _users.submitBusinessDetails(
      user.uid,
      businessName: businessName,
      gstin: gstin,
      businessAddress: businessAddress,
      businessDocUrl: businessDocUrl,
      resubmitting: resubmitting,
    );
    _user = user.copyWith(
      businessName: businessName,
      gstin: gstin,
      businessAddress: businessAddress,
      businessDocUrl: businessDocUrl,
      wholesaleApprovalStatus: resubmitting
          ? WholesaleApprovalStatus.pending
          : null,
    );
    _editingBusinessDetails = false;
    await _advance(() => _disposed);
  }

  /// Wholesaler App: reopens the business details form after a rejection.
  void editBusinessDetails() {
    if (_status != SessionStatus.awaitingApproval) return;
    _editingBusinessDetails = true;
    _setStatus(SessionStatus.needsBusinessDetails);
  }

  Future<void> _load(User? firebaseUser) async {
    final generation = ++_loadGeneration;
    bool superseded() => _disposed || generation != _loadGeneration;

    // Not awaited: nothing here depends on the old listener having gone.
    unawaited(_approvalSubscription?.cancel());
    _approvalSubscription = null;
    _editingBusinessDetails = false;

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
        // and keeps it. A wholesaler starts out pending; only an admin can
        // approve one.
        profile = UserModel(
          uid: firebaseUser.uid,
          phone: firebaseUser.phoneNumber ?? '',
          accountType: _accountType,
          wholesaleApprovalStatus: _accountType == AccountType.wholesaler
              ? WholesaleApprovalStatus.pending
              : null,
        );
        await _users.set(profile.uid, profile);
        if (superseded()) return;
      }
      _user = profile;

      if (profile.accountType != _accountType) {
        _setStatus(SessionStatus.wrongAccountType);
        return;
      }
      if (_accountType == AccountType.wholesaler) _followApproval(profile.uid);
      // Not awaited: asking to allow notifications must not hold up the app.
      unawaited(_push.register(profile.uid));

      await _advance(superseded);
    } catch (error, stackTrace) {
      if (superseded()) return;
      debugPrint('Session load failed: $error\n$stackTrace');
      _setStatus(SessionStatus.failed);
    }
  }

  /// Moves the signed-in user to the furthest state they qualify for: a
  /// wholesaler must first have sent in details and been approved, and
  /// everyone needs a serviceable delivery address.
  Future<void> _advance(bool Function() superseded) async {
    final user = _user;
    if (user == null) return;

    if (_accountType == AccountType.wholesaler) {
      if (!user.hasBusinessDetails || _editingBusinessDetails) {
        _setStatus(SessionStatus.needsBusinessDetails);
        return;
      }
      if (!user.isApprovedWholesaler) {
        _setStatus(SessionStatus.awaitingApproval);
        return;
      }
    }

    // The most recently used address is first. Zones can change, so it is
    // checked again on every launch.
    final lastUsed = user.addresses.isEmpty ? null : user.addresses.first;
    final serviceable =
        lastUsed != null &&
        await isServiceable(lat: lastUsed.lat, lng: lastUsed.lng);
    if (superseded()) return;

    _deliveryAddress = serviceable ? lastUsed : null;
    _setStatus(serviceable ? SessionStatus.ready : SessionStatus.needsLocation);
  }

  /// Watches a wholesaler's profile so the app moves on by itself the moment
  /// the admin approves or rejects them.
  void _followApproval(String uid) {
    _approvalSubscription = _users.watch(uid).listen((profile) async {
      final current = _user;
      if (profile == null || current == null || current.uid != uid) {
        return;
      }
      final changed =
          profile.wholesaleApprovalStatus != current.wholesaleApprovalStatus ||
          profile.rejectionReason != current.rejectionReason;
      if (!changed || _status != SessionStatus.awaitingApproval) return;
      _user = profile;
      try {
        await _advance(() => _disposed);
      } catch (error) {
        debugPrint('Session advance failed: $error');
        _setStatus(SessionStatus.failed);
      }
    }, onError: (Object error) => debugPrint('Profile stream failed: $error'));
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
    _approvalSubscription?.cancel();
    super.dispose();
  }
}
