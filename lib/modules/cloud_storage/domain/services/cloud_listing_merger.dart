import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';

class CloudListingMerger {
  const CloudListingMerger();

  String normalizePathKey(String path) {
    var key = path.trim();
    if (key.endsWith('/') && key != 'disk:/' && key != '/') {
      key = key.substring(0, key.length - 1);
    }
    return key.toLowerCase();
  }

  List<DiskResource> merge(List<List<DiskResource>> listings) {
    final byPath = <String, DiskResource>{};
    for (final listing in listings) {
      for (final item in listing) {
        final key = normalizePathKey(item.path);
        if (key.isEmpty) continue;
        byPath.putIfAbsent(key, () => item);
      }
    }
    return byPath.values.toList();
  }
}
