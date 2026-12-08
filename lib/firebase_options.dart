import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.windows:
        return windows;
      default:
        return android;
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDOjEMadEKHiCKwNcvaucC0l_J6zhBDAj4',
    appId: '1:641919923427:android:80475cfc4aa7b1c24281d6',
    messagingSenderId: '641919923427',
    projectId: 'pharmacyproject-925e6',
    storageBucket: 'pharmacyproject-925e6.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDOjEMadEKHiCKwNcvaucC0l_J6zhBDAj4',
    appId: '1:641919923427:android:80475cfc4aa7b1c24281d6',
    messagingSenderId: '641919923427',
    projectId: 'pharmacyproject-925e6',
    authDomain: 'pharmacyproject-925e6.firebaseapp.com',
    storageBucket: 'pharmacyproject-925e6.firebasestorage.app',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyDOjEMadEKHiCKwNcvaucC0l_J6zhBDAj4',
    appId: '1:641919923427:android:80475cfc4aa7b1c24281d6',
    messagingSenderId: '641919923427',
    projectId: 'pharmacyproject-925e6',
    authDomain: 'pharmacyproject-925e6.firebaseapp.com',
    storageBucket: 'pharmacyproject-925e6.firebasestorage.app',
  );
}