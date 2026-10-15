import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gurgalli_shared/gurgalli_shared.dart';

enum AdminSessionStatus {
  /// Working out who is signed in.
  loading,
  signedOut,

  /// Signed in, but the account does not carry the admin claim. The
  /// backend would refuse everything, so the panel does not open.
  notAdmin,

  /// A signed-in admin.
  ready,
}

/// Who is signed in to the panel, and whether they are an admin. The
/// router listens to this.
///
/// This only decides what the panel shows. What an account may actually
/// read and change is enforced by the security rules and Cloud Functions.
class AdminSession extends ChangeNotifier {
  AdminSession(this._auth);

  final AuthService _auth;

  StreamSubscription<User?>? _subscription;
  int _generation = 0;
  bool _disposed = false;

  AdminSessionStatus _status = AdminSessionStatus.loading;
  AdminSessionStatus get status => _status;

  String? _email;

  /// The signed-in account, for showing who is using the panel.
  String? get email => _email;

  void start() {
    _subscription ??= _auth.authStateChanges.listen(_load);
  }

  Future<void> signOut() => _auth.signOut();

  Future<void> _load(User? user) async {
    final generation = ++_generation;
    if (user == null) {
      _email = null;
      _set(AdminSessionStatus.signedOut);
      return;
    }
    _email = user.email;
    _set(AdminSessionStatus.loading);
    bool admin;
    try {
      // Refreshed, so a claim granted since the last sign-in counts.
      admin = await _auth.isAdmin(refresh: true);
    } catch (error) {
      debugPrint('Admin check failed: $error');
      admin = false;
    }
    if (_disposed || generation != _generation) return;
    _set(admin ? AdminSessionStatus.ready : AdminSessionStatus.notAdmin);
  }

  void _set(AdminSessionStatus status) {
    if (_disposed) return;
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription?.cancel();
    super.dispose();
  }
}
