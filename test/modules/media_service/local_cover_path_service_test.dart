import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/local_cover_path_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const service = LocalCoverPathService();

  setUp(() => baseFolderYandex = 'LM2');

  test('локальная папка downloads мапится в disk-путь обложки', () {
    expect(
      service.toDiskPath(
        localPath: '/app/downloads/BODYATTACK/BODYATTACK 100',
        downloadsBase: '/app/downloads',
      ),
      'disk:/LM2/BODYATTACK/BODYATTACK 100',
    );
  });

  test('сохраняет пробелы в имени локальной папки', () {
    expect(
      service.toDiskPath(
        localPath: '/app/downloads/PILATES/PILATES 02 ',
        downloadsBase: '/app/downloads',
      ),
      'disk:/LM2/PILATES/PILATES 02 ',
    );
  });

  test('корень downloads не даёт путь обложки', () {
    expect(
      service.toDiskPath(
        localPath: '/app/downloads',
        downloadsBase: '/app/downloads',
      ),
      isNull,
    );
  });
}
