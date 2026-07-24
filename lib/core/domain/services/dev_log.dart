import 'dart:async';
import 'dart:developer' as developer;

import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';

/// Drop-in замена `dart:developer` `log`, пишет ещё и в session_logs.txt.
void log(
  String message, {
  DateTime? time,
  int? sequenceNumber,
  int level = 0,
  String name = '',
  Zone? zone,
  Object? error,
  StackTrace? stackTrace,
}) {
  final levelName = level >= 1000
      ? 'error'
      : level >= 900
      ? 'warning'
      : level > 0 && level < 800
      ? 'debug'
      : 'info';

  SessionLogService.instance.write(
    message,
    name: name.isEmpty ? 'log' : name,
    level: levelName,
    error: error,
    stackTrace: stackTrace,
    mirrorToDeveloper: false,
  );

  developer.log(
    message,
    time: time,
    sequenceNumber: sequenceNumber,
    level: level,
    name: name,
    zone: zone,
    error: error,
    stackTrace: stackTrace,
  );
}
