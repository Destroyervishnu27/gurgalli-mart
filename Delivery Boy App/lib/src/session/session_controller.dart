import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:theMart_shared/the_mart_shared.dart';

import 'push_registrar.dart';

enum SessionStatus {
  /// Working out who is signed in.
  loading,

  /// Something failed while loading; the splash screen offers a retry.
  failed,
  signedOut,

  /// The KYC details have not been sent in yet, or are being sent again
  /// after a rejection.
  needsKyc,

  /// The details are in and the admin has not approved them (still under
  /// review, or rejected). No duty until then.
  awaitingApproval,

  /// An approved partner: the app is usable.
  ready,
}

/// Who is signed in, and their deliveries. Both are followed live, so the
/// app reacts by itself when an admin approves the partner, when an order
/// is offered, and as a delivery moves on. The router listens to this.
class SessionController extends ChangeNotifier {
  SessionController({
    required this._auth,
    required this._partners,
    required this._deliveries,
    required this._service,
    required this._push,
  });

  final AuthService _auth;
  final DeliveryPartnerRepository _partners;
  final DeliveryRepository _deliveries;
  final DeliveryService _service;
  final PushRegistrar _push;

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DeliveryPartnerModel?>? _partnerSubscription;
  StreamSubscription<List<DeliveryModel>>? _deliverySubscription;
  int _loadGeneration = 0;
  bool _disposed = false;
  bool _editingKyc = false;

  SessionStatus _status = SessionStatus.loading;
  SessionStatus get status => _status;

  DeliveryPartnerModel? _partner;
  DeliveryPartnerModel? get partner => _partner;

  List<DeliveryModel> _history = const [];

  /// Every delivery offered to this partner, newest first.
  List<DeliveryModel> get deliveries => _history;

  /// The delivery the partner is holding: an offer to answer, or a job
  /// under way. One at a time.
  DeliveryModel? get openDelivery {
    for (final delivery in _history) {
      if (delivery.isOpen) return delivery;
    }
    return null;
  }

  void start() {
    _authSubscription ??= _auth.authStateChanges.listen(_load);
  }

  /// Reloads the session after a failure.
  Future<void> retry() => _load(_auth.currentUser);

  /// Signs out, going off duty first so no order is offered to a partner
  /// who has left.
  Future<void> signOut() async {
    final partner = _partner;
    if (partner != null) {
      if (partner.isOnline) {
        try {
          await _service.goOffline();
        } catch (error) {
          debugPrint('Going off duty before sign-out failed: $error');
        }
      }
      await _push.unregister(partner.id);
    }
    await _auth.signOut();
  }

  /// Sends the KYC details and uploaded documents for the admin to review.
  /// After a rejection this puts the application back under review.
  Future<void> submitKyc({
    required String name,
    required String vehicleType,
    required String? vehicleNumber,
    required String idProofUrl,
    required String? vehicleDocUrl,
    required PartnerBankDetails bank,
  }) async {
    final partner = _partner;
    if (partner == null) return;
    final resubmitting = partner.kycStatus == KycStatus.rejected;
    await _partners.submitKyc(
      partner.id,
      name: name,
      vehicleType: vehicleType,
      vehicleNumber: vehicleNumber,
      idProofUrl: idProofUrl,
      vehicleDocUrl: vehicleDocUrl,
      bank: bank,
      resubmitting: resubmitting,
    );
    _partner = partner.copyWith(
      name: name,
      vehicleType: vehicleType,
      vehicleNumber: vehicleNumber,
      idProofUrl: idProofUrl,
      vehicleDocUrl: vehicleDocUrl,
      bank: bank,
      kycStatus: resubmitting ? KycStatus.pending : null,
    );
    _editingKyc = false;
    _advance();
  }

  /// Reopens the KYC form after a rejection.
  void editKyc() {
    if (_status != SessionStatus.awaitingApproval) return;
    _editingKyc = true;
    _setStatus(SessionStatus.needsKyc);
  }

  Future<void> _load(User? firebaseUser) async {
    final generation = ++_loadGeneration;
    bool superseded() => _disposed || generation != _loadGeneration;

    // Not awaited: nothing here depends on the old listeners having gone.
    unawaited(_partnerSubscription?.cancel());
    unawaited(_deliverySubscription?.cancel());
    _partnerSubscription = null;
    _deliverySubscription = null;
    _editingKyc = false;
    _history = const [];

    if (firebaseUser == null) {
      _partner = null;
      _setStatus(SessionStatus.signedOut);
      return;
    }

    _setStatus(SessionStatus.loading);
    try {
      final uid = firebaseUser.uid;
      var partner = await _partners.get(uid);
      if (superseded()) return;

      if (partner == null) {
        // First sign-in: register as a partner awaiting KYC. Only an admin
        // can approve one.
        partner = DeliveryPartnerModel(
          id: uid,
          name: '',
          phone: firebaseUser.phoneNumber ?? '',
        );
        await _partners.set(uid, partner);
        if (superseded()) return;
      }
      _partner = partner;
      _follow(uid);
      // Not awaited: asking to allow notifications must not hold up the app.
      unawaited(_push.register(uid));
      _advance();
    } catch (error, stackTrace) {
      if (superseded()) return;
      debugPrint('Session load failed: $error\n$stackTrace');
      _setStatus(SessionStatus.failed);
    }
  }

  /// Moves the partner to the furthest state they qualify for.
  void _advance() {
    final partner = _partner;
    if (partner == null) return;
    if (!partner.hasKycDetails || _editingKyc) {
      _setStatus(SessionStatus.needsKyc);
    } else if (!partner.isApproved) {
      _setStatus(SessionStatus.awaitingApproval);
    } else {
      _setStatus(SessionStatus.ready);
    }
  }

  void _follow(String uid) {
    _partnerSubscription = _partners.watch(uid).listen((partner) {
      if (partner == null || _partner?.id != uid) return;
      _partner = partner;
      // A failed load is retried by the partner, not from here.
      if (_status == SessionStatus.failed) return;
      _advance();
    }, onError: (Object error) => debugPrint('Partner stream failed: $error'));

    _deliverySubscription = _deliveries.watchForPartner(uid).listen((list) {
      if (_partner?.id != uid || _disposed) return;
      _history = list;
      notifyListeners();
    }, onError: (Object error) => debugPrint('Delivery stream failed: $error'));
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
    _partnerSubscription?.cancel();
    _deliverySubscription?.cancel();
    super.dispose();
  }
}
