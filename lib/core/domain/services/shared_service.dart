import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

class SharedService {
  static late SharedPreferences pref;

  static Future<void> init() async {
    pref = await SharedPreferences.getInstance();
  }

  static Future<void> sendDataString(String key, String value) async {
    await pref.setString(key, value);
  }

  static String? getDataString(String key) {
    return pref.getString(key);
  }

  static Future<void> setDataMap(String key, Map<String, dynamic> value) async {
    await pref.setString(key, jsonEncode(value));
  }

  static Map<String, dynamic>? getDataMap(String key) {
    String? data = pref.getString(key);
    return data == null ? null : Map<String, dynamic>.from(jsonDecode(data));
  }

  static Future<void> deleteData(String key) async {
    await pref.remove(key);
  }
}
