// Firebase configuration for the dev project, `gurgalli-mart-dev`.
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
    apiKey: 'AIzaSyBagMyUIOWduwfuc6RJOqmdSkEJQocOAws',
    appId: '1:303288025870:web:ff60101251f576c8c9cd5f',
    messagingSenderId: '303288025870',
    projectId: 'gurgalli-mart-dev',
    authDomain: 'gurgalli-mart-dev.firebaseapp.com',
    storageBucket: 'gurgalli-mart-dev.firebasestorage.app',
  );
}
