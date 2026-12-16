import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/network/token_provider.dart';

class FirebaseTokenProvider implements TokenProvider {
  FirebaseTokenProvider({FirebaseAuth? auth}) : _auth = auth ?? FirebaseAuth.instance;

  final FirebaseAuth _auth;

  @override
  Future<String?> getAccessToken() {
    return _auth.currentUser?.getIdToken() ?? Future<String?>.value(null);
  }

  @override
  Future<String?> refreshAccessToken() {
    return _auth.currentUser?.getIdToken(true) ?? Future<String?>.value(null);
  }
}
