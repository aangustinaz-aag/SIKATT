// Isi nilai di bawah dari Firebase Console > Project settings > Your apps.
// Lihat docs/PANDUAN-SETUP.md langkah 2.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => kIsWeb ? web : android;

  static bool get isConfigured => !web.apiKey.startsWith('ISI_');

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBDDtK4dTkvE--35OTC-cBBNJyXeuPITe8',
    appId: '1:63619326266:web:9bc4eb398416fdf79af003',
    messagingSenderId: '63619326266',
    projectId: 'sikatt',
    authDomain: 'sikatt.firebaseapp.com',
    storageBucket: 'sikatt.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBDDtK4dTkvE--35OTC-cBBNJyXeuPITe8',
    appId: '1:63619326266:android:6174c3b156bbc9be9af003',
    messagingSenderId: '63619326266',
    projectId: 'sikatt',
    storageBucket: 'sikatt.firebasestorage.app',
  );
}
