import 'package:fitplayer_flutter/core/domain/services/shared_service.dart';

/// Задержка между треками (секунды), хранится локально.
class TrackDelaySettings {
  static const String key = 'trackDelaySeconds';
  static const int maxSeconds = 30 * 60; // 30 минут

  static Duration load() {
    final sec = SharedService.pref.getInt(key) ?? 0;
    return Duration(seconds: sec.clamp(0, maxSeconds));
  }

  static Future<void> save(Duration delay) async {
    final sec = delay.inSeconds.clamp(0, maxSeconds);
    await SharedService.pref.setInt(key, sec);
  }

  static String format(Duration d) {
    if (d <= Duration.zero) return 'Выкл';
    final m = d.inMinutes;
    final s = d.inSeconds.remainder(60);
    if (m > 0 && s > 0) return '$m мин $s сек';
    if (m > 0) return '$m мин';
    return '$s сек';
  }
}
