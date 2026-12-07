import 'package:flutter/foundation.dart';

abstract final class DebugFlags {
  static const bool forcePremium = true;

  static bool get unlockPremium => kDebugMode && forcePremium;
}
