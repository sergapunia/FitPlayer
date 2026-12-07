import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_webdav_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseWebDavDate', () {
    test('парсит RFC 1123', () {
      final dt = parseWebDavDate('Wed, 21 Oct 2015 07:28:00 GMT');
      expect(dt.toUtc(), DateTime.utc(2015, 10, 21, 7, 28));
    });

    test('парсит ISO-8601', () {
      final dt = parseWebDavDate('2024-05-01T12:30:00Z');
      expect(dt.toUtc(), DateTime.utc(2024, 5, 1, 12, 30));
    });

    test('пустая/битая строка → epoch', () {
      expect(
        parseWebDavDate(null).millisecondsSinceEpoch,
        0,
      );
      expect(
        parseWebDavDate('not-a-date').millisecondsSinceEpoch,
        0,
      );
    });
  });
}
