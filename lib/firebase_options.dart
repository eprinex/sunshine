import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError('Web Firebase yapılandırması tanımlı değil.');
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return ios;
      case TargetPlatform.windows:
      case TargetPlatform.linux:
        return windows;
      default:
        throw UnsupportedError(
          'Firebase bu platform için yapılandırılmadı: $defaultTargetPlatform',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB-xo7Jw6DC67cx_CbdDyLhPPoXxpHnjg8',
    appId: '1:869609126212:android:b8e8a3656bd7f611febf11',
    messagingSenderId: '869609126212',
    projectId: 'superapp-9d985',
    storageBucket: 'superapp-9d985.firebasestorage.app',
    databaseURL: 'https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyD6jUKeYAXTifrPDmWoy7r_vjReyExVOiE',
    appId: '1:869609126212:ios:ed69cdd7bd99af38febf11',
    messagingSenderId: '869609126212',
    projectId: 'superapp-9d985',
    storageBucket: 'superapp-9d985.firebasestorage.app',
    iosBundleId: 'com.superapp',
    databaseURL: 'https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app',
  );

  /// Windows/Linux masaüstü — proje ayarları (google-services.json).
  /// Tam destek için Firebase Console'da Web/Windows uygulaması ekleyip
  /// `flutterfire configure` ile güncelleyebilirsiniz.
  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyB-xo7Jw6DC67cx_CbdDyLhPPoXxpHnjg8',
    appId: '1:869609126212:android:b8e8a3656bd7f611febf11',
    messagingSenderId: '869609126212',
    projectId: 'superapp-9d985',
    authDomain: 'superapp-9d985.firebaseapp.com',
    storageBucket: 'superapp-9d985.firebasestorage.app',
    databaseURL:
        'https://superapp-9d985-default-rtdb.europe-west1.firebasedatabase.app',
  );
}
