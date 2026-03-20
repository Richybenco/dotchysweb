import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return const FirebaseOptions(
        apiKey: "AIzaSyBIC4BUZrRYrNk1iJVT0lu26Depn0khwgc",
        authDomain: "dotchys-51b81.firebaseapp.com",
        projectId: "dotchys-51b81",
        storageBucket: "dotchys-51b81.firebasestorage.app",
        messagingSenderId: "114733044777",
        appId: "1:114733044777:web:bf535db152486cdf93f838",
        measurementId: "G-EGSZBNZ9WB",
      );
    }

    // Para Android e iOS, Flutter usará los archivos .json y .plist 
    // que ya tienes en tus carpetas correspondientes.
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        // Si no usas FlutterFire CLI, puedes dejar esto devolviendo un error 
        // o configurarlo manualmente, pero usualmente con el .json basta.
        return const FirebaseOptions(
          apiKey: 'usa-la-de-tu-google-services-json',
          appId: 'usa-la-de-tu-google-services-json',
          messagingSenderId: '114733044777',
          projectId: 'dotchys-51b81',
          storageBucket: 'dotchys-51b81.firebasestorage.app',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }
}