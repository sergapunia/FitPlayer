import 'package:fitplayer_flutter/core/domain/services/path_service.dart';
import 'package:fitplayer_flutter/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() {
    baseFolderYandex = 'LM2';
  });

  test('папка из канонического disk-пути', () {
    expect(
      PathService.extractRelativeFolderPath('disk:/LM2/BODY/101/track.mp3'),
      'BODY/101',
    );
  });

  test('файл в корне каталога — пустая папка', () {
    expect(
      PathService.extractRelativeFolderPath('disk:/LM2/intro.mp3'),
      '',
    );
  });

  test('локальный iOS/Android путь через /downloads/', () {
    expect(
      PathService.extractRelativeFolderPath(
        '/var/mobile/Containers/Data/Application/ABC/Documents/downloads/BODY/a.mp3',
      ),
      'BODY',
    );
    expect(
      PathService.extractRelativeFolderPath(
        '/data/user/0/com.example.fitplayer_flutter/app_flutter/downloads/BODY/101/a.mp3',
      ),
      'BODY/101',
    );
  });

  test('сохраняет пробелы в имени папки', () {
    expect(
      PathService.extractRelativeFolderPath(
        'disk:/LM2/PILATES/PILATES 02 /track.mp4',
      ),
      'PILATES/PILATES 02 ',
    );
    expect(
      PathService.extractRelativeFolderPath(
        'disk:/LM2/BODYBALANCE/ BODYBALANCE  100/a.mp4',
      ),
      'BODYBALANCE/ BODYBALANCE  100',
    );
  });

  test('корень обновляется при смене baseFolderYandex', () {
    baseFolderYandex = 'LM';
    expect(
      PathService.extractRelativeFolderPath('disk:/LM/BODY/a.mp3'),
      'BODY',
    );
  });
}
