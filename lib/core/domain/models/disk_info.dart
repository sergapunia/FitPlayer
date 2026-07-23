class SystemFolders {
  final String applications;
  final String downloads;

  SystemFolders({required this.applications, required this.downloads});

  factory SystemFolders.fromJson(Map<String, dynamic> json) {
    return SystemFolders(
      applications: json['applications'] ?? '',
      downloads: json['downloads'] ?? '',
    );
  }
}

class DiskInfo {
  final int trashSize;
  final int totalSpace;
  final int usedSpace;
  final SystemFolders systemFolders;

  DiskInfo({
    required this.trashSize,
    required this.totalSpace,
    required this.usedSpace,
    required this.systemFolders,
  });

  factory DiskInfo.fromJson(Map<String, dynamic> json) {
    return DiskInfo(
      trashSize: json['trash_size'] ?? 0,
      totalSpace: json['total_space'] ?? 0,
      usedSpace: json['used_space'] ?? 0,
      systemFolders: SystemFolders.fromJson(json['system_folders'] ?? {}),
    );
  }
}
