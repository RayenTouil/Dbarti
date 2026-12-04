// Fichier de configuration Firebase (généré à partir de `firebase apps:sdkconfig`).
// Ces identifiants ne sont pas secrets : ils désignent le projet. La sécurité vient
// des règles Firestore et de Firebase Authentication.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => android,
      _ => throw UnsupportedError('Dbarti est configuré pour Android et le web.'),
    };
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDeHPNX8HEbN0ROdzJ-WFNjZ1uIs28h2N4',
    appId: '1:1002913975347:web:47ca77ca520b834c1e2746',
    messagingSenderId: '1002913975347',
    projectId: 'dbari-8eb19',
    authDomain: 'dbari-8eb19.firebaseapp.com',
    storageBucket: 'dbari-8eb19.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDAqY_m5lHR_2ejXEPc_y5VJvHcQh5N-As',
    appId: '1:1002913975347:android:a1351031418b08421e2746',
    messagingSenderId: '1002913975347',
    projectId: 'dbari-8eb19',
    storageBucket: 'dbari-8eb19.firebasestorage.app',
  );
}
