import 'package:fitplayer_flutter/modules/cloud_storage/domain/services/cloud_path_mapper.dart';
import 'package:fitplayer_flutter/modules/mail_cloud/data/mail_cloud_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const mapper = CloudPathMapper();

  test('Mail preview URL требует auth, Яндекс — опционально', () {
    final mailUrl =
        'https://${MailCloudConfig.webDavHost}/LM/cover.jpg';
    final yandexUrl = 'https://downloader.disk.yandex.ru/preview/x';

    expect(mapper.isMailCloudUrl(mailUrl), isTrue);
    expect(mapper.isYandexUrl(yandexUrl), isTrue);

    final mailRequiresAuth = mapper.isMailCloudUrl(mailUrl);
    final yandexRequiresAuth = mapper.isMailCloudUrl(yandexUrl);
    expect(mailRequiresAuth, isTrue);
    expect(yandexRequiresAuth, isFalse);
  });
}
