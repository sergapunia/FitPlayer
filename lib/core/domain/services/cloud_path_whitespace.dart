

String preserveCloudPath(String path) {
  return path.replaceAll('\r', '').replaceAll('\n', '').replaceFirst(
        RegExp(r'^\s+'),
        '',
      );
}
