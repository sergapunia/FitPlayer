import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/modules/support/domain/repository/support_api_repo.dart';
import 'package:fitplayer_flutter/modules/support/domain/use_case/build_report_payload_use_case.dart';

/// Автоотправка session-логов в TG при критических ошибках (без действий юзера).
class CriticalLogReporter {
  CriticalLogReporter._();
  static final CriticalLogReporter instance = CriticalLogReporter._();

  static const Duration _cooldown = Duration(minutes: 5);
  static const Duration _debounce = Duration(seconds: 3);

  /// Сетевой/медиа шум: в session-лог пишется, в TG не шлём.
  static final List<RegExp> _noisePatterns = [
    RegExp(r'VideoError|MediaCodecVideoRenderer|Failed to load video', caseSensitive: false),
    RegExp(r'video/avc|ExoPlaybackException|MediaCodec', caseSensitive: false),
    RegExp(
      r'SocketException|ClientException|TimeoutException|HandshakeException|HttpException',
      caseSensitive: false,
    ),
    RegExp(
      r'Network is unreachable|Connection (reset|failed|refused|abort)|'
      r'Operation timed out|Software caused connection abort|'
      r'Internet connection appears to be offline|Failed host lookup',
      caseSensitive: false,
    ),
    RegExp(r'cloud-api\.yandex\.net|yandex\.net/v1/disk', caseSensitive: false),
    RegExp(
      r'cloud_firestore/(unavailable|permission-denied)|'
      r'firestore/unavailable|RESOURCE_EXHAUSTED|Quota exceeded',
      caseSensitive: false,
    ),
  ];

  DateTime? _lastSentAt;
  bool _sending = false;
  Timer? _debounceTimer;
  String? _pendingReason;

  void schedule({required String reason}) {
    if (isNoise(reason)) return;

    _pendingReason = reason;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounce, () {
      final r = _pendingReason;
      if (r == null) return;
      unawaited(_send(r));
    });
  }

  static bool isNoise(String reason) {
    final text = reason.trim();
    if (text.isEmpty) return true;
    for (final re in _noisePatterns) {
      if (re.hasMatch(text)) return true;
    }
    return false;
  }

  Future<void> _send(String reason) async {
    if (_sending) return;
    if (isNoise(reason)) return;
    final now = DateTime.now();
    if (_lastSentAt != null && now.difference(_lastSentAt!) < _cooldown) {
      return;
    }
    if (!SessionLogService.instance.isInitialized) return;

    _sending = true;
    try {
      await SessionLogService.instance.runWithoutAutoReport(() async {
        SessionLogService.instance.write(
          'Auto-report scheduled: $reason',
          name: 'auto_report',
          level: 'info',
        );

        final authUser = FirebaseAuth.instance.currentUser;
        final logFile = await SessionLogService.instance.ensureFile();
        final result = await SupportApiRepo().sendReport(
          comment: 'AUTO CRITICAL\n$reason',
          telegram: '',
          userId: authUser?.uid ?? '',
          email: authUser?.email ?? '',
          phone: authUser?.phoneNumber ?? '',
          platform: Platform.operatingSystem,
          appVersion: BuildReportPayloadUseCase.defaultAppVersion,
          subscriptionInfo: 'auto',
          logFilePath: logFile.path,
        );

        SessionLogService.instance.write(
          result.success
              ? 'Auto-report sent (sent=${result.sent})'
              : 'Auto-report failed: ${result.message}',
          name: 'auto_report',
          level: result.success ? 'info' : 'warning',
        );

        if (result.success) {
          _lastSentAt = DateTime.now();
        }
      });
    } catch (e, st) {
      SessionLogService.instance.write(
        'Auto-report exception: $e',
        name: 'auto_report',
        level: 'warning',
        error: e,
        stackTrace: st,
      );
    } finally {
      _sending = false;
    }
  }
}
