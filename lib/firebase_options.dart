import 'package:firebase_core/firebase_core.dart';
import 'dart:io' show Platform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (Platform.isIOS || Platform.isMacOS) {
      return const FirebaseOptions(
        apiKey: 'AIzaSyCPkbwaWwFuL25IZlad4GXvVW9jOwerFMM',
        appId: '1:735764717369:ios:b15088ba1fc5ea025852e8',
        messagingSenderId: '735764717369',
        projectId: 'fit-player-man',
        storageBucket: 'fit-player-man.firebasestorage.app',
        iosBundleId: 'com.example.fitplayerFlutter',
      );
    }

    // Android
    return const FirebaseOptions(
      apiKey: 'AIzaSyBIzmrM1RAaB0nEZk1-SnrgU0QVwZMeYUo',
      appId: '1:735764717369:android:e2ec625957faa6a55852e8',
      messagingSenderId: '735764717369',
      projectId: 'fit-player-man',
      storageBucket: 'fit-player-man.firebasestorage.app',
    );
  }
}
