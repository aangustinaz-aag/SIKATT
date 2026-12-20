// Isi nilai di bawah dari Firebase Console > Project settings > Your apps.
// Lihat docs/PANDUAN-SETUP.md langkah 2.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => kIsWeb ? web : android;

  static bool get isConfigured => !web.apiKey.startsWith('ISI_');

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'ISI_WEB_API_KEY',
    appId: 'ISI_WEB_APP_ID',
    messagingSenderId: 'ISI_SENDER_ID',
    projectId: 'ISI_PROJECT_ID',
    authDomain: 'ISI_PROJECT_ID.firebaseapp.com',
    storageBucket: 'ISI_PROJECT_ID.appspot.com',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'ISI_ANDROID_API_KEY',
    appId: 'ISI_ANDROID_APP_ID',
    messagingSenderId: 'ISI_SENDER_ID',
    projectId: 'ISI_PROJECT_ID',
    storageBucket: 'ISI_PROJECT_ID.appspot.com',
  );
}
