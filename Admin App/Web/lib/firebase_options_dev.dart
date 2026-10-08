// Firebase configuration for the dev project, `the-mart-app-dev`.
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Default [FirebaseOptions] for the Admin Web panel, which runs only in a
/// browser.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError(
      'The Admin Web panel runs only in a browser. The Admin Mobile app has '
      'its own Firebase options.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAAEomV2jT1R4AyfUbvIKQbo5J3MQ5M_O8',
    appId: '1:280241504408:web:5df4fe9d7b72a39dec90ed',
    messagingSenderId: '280241504408',
    projectId: 'the-mart-app-dev',
    authDomain: 'the-mart-app-dev.firebaseapp.com',
    storageBucket: 'the-mart-app-dev.firebasestorage.app',
  );
}
