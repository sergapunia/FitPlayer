import 'package:fitplayer_flutter/modules/media_service/domain/use_case/chek_type_files_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('.mpeg считается видео, не аудио', () {
    expect(
      ChekTypeFilesService.chekTypeFileFromName('lesson.mpeg'),
      TypeFile.video,
    );
  });

  test('flac и opus в аудиоочереди', () {
    expect(
      ChekTypeFilesService.chekTypeFileFromName('set.flac'),
      TypeFile.audio,
    );
    expect(
      ChekTypeFilesService.chekTypeFileFromName('voice.opus'),
      TypeFile.audio,
    );
  });

  test('mp3 остаётся аудио, mp4 — видео, pdf — pdf', () {
    expect(ChekTypeFilesService.chekTypeFileFromName('a.mp3'), TypeFile.audio);
    expect(ChekTypeFilesService.chekTypeFileFromName('a.mp4'), TypeFile.video);
    expect(ChekTypeFilesService.chekTypeFileFromName('a.pdf'), TypeFile.pdf);
  });
}
