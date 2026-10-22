import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';
import 'package:fitplayer_flutter/modules/auth/domain/use_case/firebase_auth_service.dart';

class AuthRepo {
  static Future<String> registerUser(String email, String password) async {
    try {
      UserCredential cred = await FirebaseAuthService.shared.signUpWithEmail(
        email: email,
        password: password,
      );
      if (cred.user == null) {
        return 'Ошибка при регистрации. Попробуйте позже';
      }
      await setNewUserToDatabase(cred.user!.email!, cred.user!.uid);
      try {
        await FirebaseAuthService.shared.sendEmailVerification();
      } on FirebaseAuthException catch (e) {
        log('sendEmailVerification failed: ${e.code}');
        // Аккаунт создан — пусть пользователь запросит письмо снова.
      }
      return 'verify-email-sent';
    } on FirebaseAuthException catch (e) {
      log('Error register user $e');
      return e.code;
    }
  }

  static Future<String> loginUser(String email, String password) async {
    try {
      UserCredential cred = await FirebaseAuthService.shared.signInWithEmail(
        email: email,
        password: password,
      );
      if (cred.user == null) {
        return 'Ошибка при входе. Попробуйте позже';
      }
      await setNewUserToDatabase(cred.user!.email!, cred.user!.uid);
      return 'ok';
    } on FirebaseAuthException catch (e) {
      log('Error login user $e');
      return e.code;
    }
  }

  static Future<String> resendVerificationEmail() async {
    try {
      await FirebaseAuthService.shared.sendEmailVerification();
      return 'verify-email-sent';
    } on FirebaseAuthException catch (e) {
      log('resendVerificationEmail: ${e.code}');
      return e.code;
    }
  }

  static Future<bool> refreshEmailVerified() async {
    try {
      return await FirebaseAuthService.shared.reloadAndCheckEmailVerified();
    } catch (e) {
      log('refreshEmailVerified: $e');
      return false;
    }
  }

  static Future<String> sendPasswordReset(String email) async {
    try {
      await FirebaseAuthService.shared.sendPasswordResetEmail(email);
      return 'reset-email-sent';
    } on FirebaseAuthException catch (e) {
      log('sendPasswordReset: ${e.code}');
      return e.code;
    }
  }

  static Future<UserModel> setNewUserToDatabase(String email, String id) async {
    FirebaseFirestore firestore = FirebaseFirestore.instance;
    UserModel user = UserModel(email: email, subscription: null);
    UserModel? isExistUser = await userExist("Users", id);
    if (isExistUser == null) {
      await firestore.collection("Users").doc(id).set({
        ...user.toMap(),
        'createDate': FieldValue.serverTimestamp(),
      });
      DocumentSnapshot doc = await firestore.collection("Users").doc(id).get();
      return UserModel.fromMap(doc.data() as Map<String, dynamic>);
    }
    return isExistUser;
  }

  static Future<UserModel?> userExist(String collection, String docId) async {
    try {
      final docRef = FirebaseFirestore.instance.collection(collection).doc(docId);
      final docSnapshot = await docRef.get();
      if (docSnapshot.exists) {
        return UserModel.fromMap(docSnapshot.data() as Map<String, dynamic>);
      }
    } catch (e) {
      log('userExist parse failed: $e');
    }
    return null;
  }

  static Future<UserModel> updateUser(String id, UserModel newUser) async {
    FirebaseFirestore firestore = FirebaseFirestore.instance;
    await firestore.collection("Users").doc(id).set(
          newUser.toMap(),
          SetOptions(merge: true),
        );
    return newUser;
  }

  static Future<void> updateTelegramNick(String id, String telegramNick) async {
    await FirebaseFirestore.instance.collection('Users').doc(id).set(
      {'telegramNick': telegramNick.isEmpty ? null : telegramNick},
      SetOptions(merge: true),
    );
  }
  
  static Future<bool> deleteUser(
    String id,
    String email,
    String password,
  ) async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        log("Ошибка: Пользователь не найден. Возможно, нужно войти в систему.");
        return false;
      }
      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );
      await user.reauthenticateWithCredential(credential);
      await user.delete();
      FirebaseFirestore firestore = FirebaseFirestore.instance;
      await firestore.collection("Users").doc(id).delete();
      log("Аккаунт успешно удален.");
      return true;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        log(
          "Ошибка: Требуется недавняя аутентификация. Попробуйте войти заново.",
        );
      } else if (e.code == 'wrong-password') {
        log("Ошибка: Неверный пароль.");
      } else if (e.code == 'user-not-found') {
        log("Ошибка: Пользователь не найден.");
      } else if (e.code == 'invalid-email') {
        log("Ошибка: Неверный email.");
      } else {
        log("Ошибка Firebase: ${e.message}");
      }
      return false;
    } catch (e) {
      log("Непредвиденная ошибка: $e");
      return false;
    }
  }
}
