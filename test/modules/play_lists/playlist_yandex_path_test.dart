import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_yandex_path.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => baseFolderYandex = 'LM2');

  test('пустой folder → файл в корне контента', () {
    final track = TrackInPlaylist(name: 'intro.mp3', path: '');
    expect(PlaylistYandexPath.toDiskPath(track), 'disk:/LM2/intro.mp3');
  });

  test('относительная папка собирается обратно в disk-путь', () {
    final track = TrackInPlaylist(name: 'a.mp3', path: 'BODY/101');
    expect(
      PlaylistYandexPath.toDiskPath(track),
      'disk:/LM2/BODY/101/a.mp3',
    );
    expect(PlaylistYandexPath.toDiskResource(track).type, 'file');
  });
}
