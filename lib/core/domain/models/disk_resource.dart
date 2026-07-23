class DiskResource {
  final String name;
  final String path;
  final String type;
  final int size;
  final DateTime modified;

  DiskResource({
    required this.name,
    required this.path,
    required this.type,
    required this.size,
    required this.modified,
  });

  factory DiskResource.fromJson(Map<String, dynamic> json) {
    return DiskResource(
      name: json['name'] ?? '',
      path: json['path'] ?? '',
      type: json['type'] ?? '',
      size: json['size'] ?? 0,
      modified:
          json['modified'] != null
              ? DateTime.parse(json['modified'])
              : DateTime.now(),
    );
  }

  @override
  String toString() {
    return "name: $name, path: $path, type: $type, size: $size";
  }

  // Добавляем метод empty() для удобства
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
