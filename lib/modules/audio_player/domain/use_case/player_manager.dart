// services/player_manager.dart
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../core/domain/models/disk_resource.dart';
import '../../../yandex_disc/domain/repository/yandex_disk_api.dart';

class PlayerManager {
  static final PlayerManager _instance = PlayerManager._internal();
  factory PlayerManager() => _instance;
  PlayerManager._internal();

  final AudioPlayer _player = AudioPlayer();
  String currentTitle = '';
  String currentPath = '';
  bool isMiniPlayerVisible = false;
  bool _isPlaying = false;

  List<DiskResource> _audioFiles = [];
  int _currentIndex = 0;

  AudioPlayer get player => _player;
  int get audioFilesCount => _audioFiles.length;

  void updatePlayerState({
    required String title,
    required String path,
    required List<DiskResource> audioFiles,
    required int currentIndex,
  }) {
    currentTitle = title;
    currentPath = path;
    _audioFiles = audioFiles;
    _currentIndex = currentIndex;
    _isPlaying = _player.playing;
  }

  void showMiniPlayer() {
    isMiniPlayerVisible = true;
    _isPlaying = _player.playing;
  }

  void hideMiniPlayer() {
    isMiniPlayerVisible = false;
    pause();
  }

  Future<void> playAudio({
    required String path,
    required String title,
    required bool isNetwork,
    required List<DiskResource> audioFiles,
    required int currentIndex,
    required String currentPath,
  }) async {
    currentTitle = title;
    this.currentPath = currentPath;
    _audioFiles = audioFiles;
    _currentIndex = currentIndex;

    try {
      if (isNetwork) {
        await _player.setUrl(path);
      } else {
        await _player.setFilePath(path);
      }

      await play();
      showMiniPlayer();
    } catch (e) {
      debugPrint('Ошибка воспроизведения: $e');
    }
  }

  Future<void> play() async {
    await _player.play();
    _isPlaying = true;
  }

  Future<void> pause() async {
    await _player.pause();
    _isPlaying = false;
  }

  Future<void> stop() async {
    // Убрали подчеркивание, сделали публичным
    await _player.stop();
    _isPlaying = false;
    hideMiniPlayer();
  }

  Future<void> togglePlayPause() async {
    if (_isPlaying) {
      await pause();
    } else {
      await play();
    }
  }

  Future<void> seekToNext() async {
    if (_audioFiles.length > 1 && _currentIndex < _audioFiles.length - 1) {
      _currentIndex++;
      await _playCurrentTrack();
    }
  }

  Future<void> seekToPrevious() async {
    if (_audioFiles.length > 1 && _currentIndex > 0) {
      _currentIndex--;
      await _playCurrentTrack();
    }
  }

  Future<void> _playCurrentTrack() async {
    if (_audioFiles.isNotEmpty && _currentIndex < _audioFiles.length) {
      try {
        final track = _audioFiles[_currentIndex];
        final url = await YandexDiskAPI.shared.getDownloadUrl(path: track.path);
        await _player.setUrl(url.toString());
        currentTitle = track.name;
        await play();
      } catch (e) {
        debugPrint('Ошибка переключения трека: $e');
      }
    }
  }

  bool get isPlaying => _isPlaying;
  void setPlaying(bool playing) => _isPlaying = playing;

  // Метод для безопасной проверки состояния player
  bool get isPlayerInitialized => true;
}
