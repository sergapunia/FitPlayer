import 'package:fitplayer_flutter/modules/payment/domain/services/map_value_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MapValueParser.toInt', () {
    test('accepts int, double, string and first list item', () {
      expect(MapValueParser.toInt(79900), 79900);
      expect(MapValueParser.toInt(79900.9), 79900);
      expect(MapValueParser.toInt(' 30000 '), 30000);
      expect(MapValueParser.toInt(['90']), 90);
      expect(MapValueParser.toInt('bad', 7), 7);
      expect(MapValueParser.toInt(null), 0);
    });
  });

  group('MapValueParser.toEpochMs', () {
    test('reads DateTime and numeric epoch', () {
      final dt = DateTime.utc(2026, 10, 22);
      expect(MapValueParser.toEpochMs(dt), dt.millisecondsSinceEpoch);
      expect(MapValueParser.toEpochMs(dt.millisecondsSinceEpoch), dt.millisecondsSinceEpoch);
      expect(MapValueParser.toEpochMs('${dt.millisecondsSinceEpoch}'), dt.millisecondsSinceEpoch);
      expect(MapValueParser.toEpochMs(null), isNull);
    });
  });
}
