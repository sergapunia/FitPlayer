class DiskResource {
  final String name;
  final String path;
  final String type;
  final int size;
  final DateTime modified;
  /// URL превью из API Яндекс.Диска (если есть).
  final String? preview;

  DiskResource({
    required this.name,
    required this.path,
    required this.type,
    required this.size,
    required this.modified,
    this.preview,
  });

  factory DiskResource.fromJson(Map<String, dynamic> json) {
    String? preview = json['preview'] as String?;
    if (preview == null || preview.isEmpty) {
      final sizes = json['sizes'];
      if (sizes is List && sizes.isNotEmpty) {
        for (final sizeName in ['XXL', 'XL', 'L', 'M', 'S', 'DEFAULT']) {
          for (final s in sizes) {
            if (s is Map && s['name'] == sizeName && s['url'] is String) {
              preview = s['url'] as String;
              break;
            }
          }
          if (preview != null) break;
        }
        if (preview == null) {
          final first = sizes.first;
          if (first is Map && first['url'] is String) {
            preview = first['url'] as String;
          }
        }
      }
    }
    return DiskResource(
      name: json['name'] ?? '',
      path: json['path'] ?? '',
      type: json['type'] ?? '',
      size: json['size'] ?? 0,
      modified:
          json['modified'] != null
              ? DateTime.parse(json['modified'])
              : DateTime.now(),
      preview: preview,
    );
  }

  DiskResource copyWith({
    String? name,
    String? path,
    String? type,
    int? size,
    DateTime? modified,
    String? preview,
  }) {
    return DiskResource(
      name: name ?? this.name,
      path: path ?? this.path,
      type: type ?? this.type,
      size: size ?? this.size,
      modified: modified ?? this.modified,
      preview: preview ?? this.preview,
    );
  }

  @override
  String toString() {
    return "name: $name, path: $path, type: $type, size: $size, preview: ${preview != null}";
  }

  static DiskResource empty() {
    return DiskResource(
      name: '',
      path: '',
      type: '',
      size: 0,
      modified: DateTime.now(),
    );
  }
}
