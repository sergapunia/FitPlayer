/// Пути облака сохраняют пробелы в именах папок.
/// Срезаем только случайный отступ слева и переводы строк.
String preserveCloudPath(String path) {
  return path.replaceAll('\r', '').replaceAll('\n', '').replaceFirst(
        RegExp(r'^\s+'),
        '',
      );
}
