/// Безопасный разбор Firestore / JSON значений.
class MapValueParser {
  const MapValueParser._();

  static int toInt(dynamic value, [int fallback = 0]) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? fallback;
    if (value is Iterable && value.isNotEmpty) {
      return toInt(value.first, fallback);
    }
    final ms = _epochMs(value);
    if (ms != null) return ms;
    return fallback;
  }

  static String toText(dynamic value, [String fallback = '']) {
    if (value == null) return fallback;
    final text = value.toString().trim();
    return text.isEmpty ? fallback : text;
  }

  static bool toBool(dynamic value, [bool fallback = true]) {
    if (value is bool) return value;
    if (value == null) return fallback;
    return value.toString().toLowerCase() != 'false';
  }

  /// Timestamp / DateTime / epoch ms → миллисекунды.
  static int? toEpochMs(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim());
    return _epochMs(value);
  }

  static int? _epochMs(dynamic value) {
    if (value is DateTime) return value.millisecondsSinceEpoch;
    try {
      final ms = (value as dynamic).millisecondsSinceEpoch;
      if (ms is int) return ms;
      if (ms is num) return ms.toInt();
    } catch (_) {}
    return null;
  }
}
