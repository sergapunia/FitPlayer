import 'package:fitplayer_flutter/modules/mail_cloud/domain/services/mail_cloud_browse_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const browse = MailCloudBrowseService();

  test('normalizePath сохраняет концевой пробел имени папки', () {
    expect(
      browse.normalizePath('/LM2/PILATES/PILATES 02 /'),
      '/LM2/PILATES/PILATES 02 ',
    );
    expect(
      browse.fileName('/LM2/PILATES/PILATES 02 /'),
      'PILATES 02 ',
    );
  });

  test('normalizePath сохраняет пробел в начале имени папки', () {
    expect(
      browse.normalizePath('/LM2/BODYBALANCE/ BODYBALANCE  100/'),
      '/LM2/BODYBALANCE/ BODYBALANCE  100',
    );
  });
}
