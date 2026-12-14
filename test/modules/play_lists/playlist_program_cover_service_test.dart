import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/playlist_model.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/models/track_in_playlist.dart';
import 'package:fitplayer_flutter/modules/play_lists/domain/services/playlist_program_cover_service.dart';
import 'package:flutter_test/flutter_test.dart';

PlaylistModel _play(List<TrackInPlaylist> tracks) => PlaylistModel(
      id: '1',
      name: 'Мой плейлист',
      tracks: tracks,
    );

void main() {
  const service = PlaylistProgramCoverService();

  setUp(() => baseFolderYandex = 'LM2');

  test('пустой плейлист без обложки программы', () {
    expect(service.resolve(_play(const [])), isNull);
  });

  test('берёт папку выпуска и имя программы как у каталога', () {
    final cover = service.resolve(
      _play([
        TrackInPlaylist(
          name: '01 Intro.mp3',
          path: 'BODYATTACK/BODYATTACK 100/MUSIC',
        ),
      ]),
    );
    expect(cover, isNotNull);
    expect(cover!.programName, 'BODYATTACK 100');
    expect(cover.folderDiskPath, 'disk:/LM2/BODYATTACK/BODYATTACK 100');
  });

  test('сохраняет пробелы в имени папки программы', () {
    final cover = service.resolve(
      _play([
        TrackInPlaylist(
          name: 'track.mp3',
          path: 'PILATES/PILATES 02 /MUSIC',
        ),
      ]),
    );
    expect(cover, isNotNull);
    expect(cover!.folderDiskPath, 'disk:/LM2/PILATES/PILATES 02 ');
  });
}
