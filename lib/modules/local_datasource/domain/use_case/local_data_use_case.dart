import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';
import 'package:fitplayer_flutter/modules/auth/domain/models/user_model.dart';

class LocalDataUseCase {
  static Future<void> saveIdUser(String? id) async {
    if (id == null) {
      await SharedService.pref.remove("uidUser");
    } else {
      await SharedService.sendDataString("uidUser", id);
    }
  }

  static String? getUidUser() {
    return SharedService.getDataString("uidUser");
  }

  static Future<void> saveUserData(UserModel? user) async {
    if (user == null) {
      await SharedService.pref.remove("userData");
    } else {
      await SharedService.setDataMap("userData", user.toShared());
    }
  }

  static UserModel? getUserData() {
    Map<String, dynamic>? data = SharedService.getDataMap("userData");
    if (data != null) {
      return UserModel.fromShared(data);
    }
    return null;
  }
}
