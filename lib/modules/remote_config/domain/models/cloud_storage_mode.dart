enum CloudStorageMode {
  auto,
  yandex,
  mail;

  static CloudStorageMode fromWire(Object? raw) {
    final value = (raw ?? 'auto').toString().trim().toLowerCase();
    return switch (value) {
      'yandex' || 'yandex_disk' || 'ya' => CloudStorageMode.yandex,
      'mail' || 'mail_cloud' || 'mailru' => CloudStorageMode.mail,
      _ => CloudStorageMode.auto,
    };
  }

  String get wireValue => switch (this) {
        CloudStorageMode.auto => 'auto',
        CloudStorageMode.yandex => 'yandex',
        CloudStorageMode.mail => 'mail',
      };
}
