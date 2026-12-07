import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_listing_merger.dart';
import 'package:flutter_test/flutter_test.dart';

DiskResource _item(String name, String path, {String type = 'dir'}) =>
    DiskResource(
      name: name,
      path: path,
      type: type,
      size: 0,
      modified: DateTime.utc(2024),
    );

void main() {
  const merger = CloudListingMerger();

  test('объединяет уникальные пути с двух дисков', () {
    final merged = merger.merge([
      [_item('A', 'disk:/LM/A/')],
      [_item('B', 'disk:/LM/B/')],
    ]);
    expect(merged.map((e) => e.name).toSet(), {'A', 'B'});
  });

  test('при одинаковом пути приоритет у первого списка (Яндекс)', () {
    final merged = merger.merge([
      [_item('from-yandex', 'disk:/LM/Same/')],
      [_item('from-mail', 'disk:/LM/Same/')],
    ]);
    expect(merged, hasLength(1));
    expect(merged.single.name, 'from-yandex');
  });

  test('нормализует trailing slash', () {
    final merged = merger.merge([
      [_item('X', 'disk:/LM/X/')],
      [_item('X-mail', 'disk:/LM/X')],
    ]);
    expect(merged, hasLength(1));
    expect(merged.single.name, 'X');
  });
}
