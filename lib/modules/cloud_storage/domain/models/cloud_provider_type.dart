enum CloudProviderType {
  yandex('Яндекс.Диск'),
  mailCloud('Облако Mail.ru');

  final String displayName;
  const CloudProviderType(this.displayName);

  String get shortLabel => switch (this) {
        CloudProviderType.yandex => 'Я',
        CloudProviderType.mailCloud => 'M',
      };
}
