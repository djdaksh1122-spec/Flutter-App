import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Firebase configuration options for different platforms.
///
/// IMPORTANT: Replace these placeholder values with your actual Firebase config!
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    return android;
  }

  // REPLACE THESE WITH YOUR ACTUAL FIREBASE CONFIG
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBmGVt5X64NztXVoSojHSRD7fZFk-4oAlo',
    appId: '1:410663405969:web:71cfd2e0b6270564cab230',
    messagingSenderId: '410663405969',
    projectId: 'attendance-sync-3d9ec',
    authDomain: 'attendance-sync-3d9ec.firebaseapp.com',
    storageBucket: 'attendance-sync-3d9ec.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBmGVt5X64NztXVoSojHSRD7fZFk-4oAlo',
    appId: '1:410663405969:android:06fb2988ccbe877dcab230',
    messagingSenderId: '410663405969',
    projectId: 'attendance-sync-3d9ec',
    storageBucket: 'attendance-sync-3d9ec.firebasestorage.app',
  );
}
