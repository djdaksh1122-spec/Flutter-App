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
    apiKey: 'AIzaSyDemo_Replace_With_Your_Key',
    appId: '1:123456789:web:abcdef123456',
    messagingSenderId: '123456789',
    projectId: 'attendance-sync-demo',
    authDomain: 'attendance-sync-demo.firebaseapp.com',
    storageBucket: 'attendance-sync-demo.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDemo_Replace_With_Your_Key',
    appId: '1:123456789:android:abcdef123456',
    messagingSenderId: '123456789',
    projectId: 'attendance-sync-demo',
    storageBucket: 'attendance-sync-demo.appspot.com',
  );
}
