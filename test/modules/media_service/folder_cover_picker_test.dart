import 'package:fitplayer_flutter/core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/media_service/domain/services/folder_cover_picker.dart';
import 'package:flutter_test/flutter_test.dart';

DiskResource _file(
  String name, {
  String? preview,
  String type = 'file',
}) {
  return DiskResource(
    name: name,
    path: 'disk:/LM2/X/$name',
    type: type,
    size: 1,
    modified: DateTime.utc(2024),
    preview: preview,
  );
}

void main() {
  const picker = FolderCoverPicker();

  test('приоритет Masterclass preview', () {
    final url = picker.pickPreviewUrl([
      _file('notes.pdf', preview: 'https://p/pdf'),
      _file('clip.mp4', preview: 'https://p/video'),
      _file('BODYPUMP 100 Masterclass.m4v', preview: 'https://p/master'),
    ]);
    expect(url, 'https://p/master');
  });

  test('если нет master — берёт видео', () {
    final url = picker.pickPreviewUrl([
      _file('book.pdf', preview: 'https://p/pdf'),
      _file('release.mkv', preview: 'https://p/video'),
    ]);
    expect(url, 'https://p/video');
  });

  test('pickImageFile предпочитает cover.jpg', () {
    final file = picker.pickImageFile([
      _file('random.png'),
      _file('cover.jpg'),
      _file('notes.pdf'),
    ]);
    expect(file?.name, 'cover.jpg');
  });

  test('pickPreviewUrl без видео берёт картинку', () {
    final url = picker.pickPreviewUrl([
      _file('cover.jpg', preview: 'https://p/cover'),
      _file('release.mkv'),
    ]);
    expect(url, 'https://p/cover');
  });

  test('childDirsToProbe пропускает MUSIC', () {
    final dirs = picker.childDirsToProbe(
      [
        _file('MUSIC', type: 'dir'),
        _file('BODYPUMP 100', type: 'dir'),
        _file('BODYPUMP 101', type: 'dir'),
      ],
      skipDir: (name) => name.toLowerCase() == 'music',
    );
    expect(dirs.map((e) => e.name).toList(), ['BODYPUMP 100', 'BODYPUMP 101']);
  });
}
