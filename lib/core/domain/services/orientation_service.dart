import 'package:flutter/services.dart';

/// Портрет по умолчанию; landscape только на полноэкранном видео.
class OrientationService {
  OrientationService._();

  static const List<DeviceOrientation> _portraitOnly = [
    DeviceOrientation.portraitUp,
  ];

  static const List<DeviceOrientation> _videoFullscreen = [
    DeviceOrientation.portraitUp,
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ];

  static Future<void> lockPortrait() {
    return SystemChrome.setPreferredOrientations(_portraitOnly);
  }

  static Future<void> allowVideoFullscreen() {
    return SystemChrome.setPreferredOrientations(_videoFullscreen);
  }
}
