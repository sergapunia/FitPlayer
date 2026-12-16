import 'dart:io';
import 'dart:ui';

import 'package:fitplayer_flutter/core/domain/services/session_log_service.dart';
import 'package:fitplayer_flutter/modules/support/domain/use_case/build_report_payload_use_case.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class SessionLogShareService {
  const SessionLogShareService();


  Future<void> share({
    required SupportReportPayload payload,
    Rect? sharePositionOrigin,
  }) async {
    final file = await _buildFile(payload);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'text/plain')],
        sharePositionOrigin: sharePositionOrigin,
      ),
    );
  }

  Future<File> _buildFile(SupportReportPayload payload) async {

    final logBytes = await SessionLogService.instance.snapshotUtf8Bytes();
    final dir = await getTemporaryDirectory();
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final file = File('${dir.path}/fitplayer_logs_$stamp.txt');

    final sink = file.openWrite();
    sink.write(_header(payload));
    sink.add(logBytes);
    await sink.flush();
    await sink.close();

    appLog(
      'Session logs prepared for manual share (${logBytes.length} bytes)',
      name: 'support',
    );
    return file;
  }


  String _header(SupportReportPayload payload) {
    final fields = <String, String>{
      'Firebase UID': payload.userId,
      'Email': payload.email,
      'Phone': payload.phone,
      'Platform': payload.platform,
      'App version': payload.appVersion,
      'Subscription': payload.subscriptionInfo,
      'Created': DateTime.now().toIso8601String(),
    };
    final buffer = StringBuffer('=== Fit Player report ===\n');
    for (final entry in fields.entries) {
      if (entry.value.isEmpty) continue;
      buffer.writeln('${entry.key}: ${entry.value}');
    }
    buffer.writeln('=========================\n');
    return buffer.toString();
  }
}
