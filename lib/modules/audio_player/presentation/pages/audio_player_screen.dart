import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../../../../core/domain/models/disk_resource.dart';
import 'package:fitplayer_flutter/modules/cloud_storage/domain/repository/cloud_storage_repository.dart';

class AudioPlayerScreen extends StatefulWidget {
  const AudioPlayerScreen({
    super.key,
    required this.path,
    required this.title,
    this.isNetwork = false,
    this.audioFiles = const [],
    this.localPaths = const [],
    this.currentIndex = 0,
    this.currentPath = '',
  });

  final String path;
  final String title;
  final bool isNetwork;
  final List<DiskResource> audioFiles;
  final List<String> localPaths;
  final int currentIndex;
  final String currentPath;

  @override
  State<AudioPlayerScreen> createState() => _AudioPlayerScreenState();
}

class _AudioPlayerScreenState extends State<AudioPlayerScreen> {
  final AudioPlayer _player = AudioPlayer();
  bool _ready = false;
  int _currentTrackIndex = 0;
  bool _isFirstBackPress = true;
  ImageProvider? _albumArt;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _currentTrackIndex = widget.currentIndex;
    _init();
  }

  Future<void> _init() async {
    try {
      if (widget.audioFiles.length > 1) {
        // Создаем плейлист из нескольких треков
        await _setupPlaylist();
      } else {
        // Одиночный трек
        if (widget.isNetwork) {
          await _player.setUrl(widget.path);
        } else {
          await _player.setFilePath(widget.path);
        }
      }

      setState(() {
        _ready = true;
        _loading = false;
      });

      _player.play();
      _loadAlbumArt();
    } catch (e) {
      debugPrint('Ошибка инициализации аудиоплеера: $e');
      setState(() {
        _loading = false;
        _error = 'Не удалось загрузить аудио: $e';
      });
    }
  }

  Future<void> _setupPlaylist() async {
    try {
      final playlist = ConcatenatingAudioSource(children: []);

      if (widget.isNetwork) {
        // Сетевой режим
        for (final track in widget.audioFiles) {
          final url = await CloudStorageRepository.shared.getDownloadUrl(
            path: track.path,
          );
          final headers =
              CloudStorageRepository.shared.authHeadersForUrl(url.toString());
          playlist.add(AudioSource.uri(url, headers: headers));
        }
      } else {
        // Локальный режим - используем скачанные файлы
        for (final localPath in widget.localPaths) {
          playlist.add(AudioSource.file(localPath));
        }
      }

      await _player.setAudioSource(
        playlist,
        initialIndex: _currentTrackIndex,
        initialPosition: Duration.zero,
      );

      // Слушаем завершение треков для обновления UI
      _player.currentIndexStream.listen((index) {
        if (index != null && index != _currentTrackIndex) {
          setState(() {
            _currentTrackIndex = index;
            _isFirstBackPress = true;
          });
          _loadAlbumArt();
        }
      });
    } catch (e) {
      debugPrint('Ошибка создания плейлиста: $e');
      // Fallback: воспроизводим только текущий трек
      if (widget.isNetwork) {
        await _player.setUrl(widget.path);
      } else {
        await _player.setFilePath(widget.path);
      }
    }
  }

  Future<void> _loadAlbumArt() async {
    try {
      ImageProvider? albumArt;

      if (widget.currentPath.isNotEmpty) {
        final trackName = _getCurrentTrackTitle();
        final coverUrl = await CloudStorageRepository.shared.findAlbumArt(
          trackName,
          widget.currentPath,
        );

        if (coverUrl != null) {
          albumArt = NetworkImage(coverUrl);
        }
      }

      setState(() {
        _albumArt = albumArt ?? _getDefaultAlbumArt();
      });
    } catch (e) {
      debugPrint('Ошибка загрузки обложки: $e');
      setState(() {
        _albumArt = _getDefaultAlbumArt();
      });
    }
  }

  ImageProvider _getDefaultAlbumArt() {
    return const NetworkImage(
      'https://cdn-icons-png.flaticon.com/512/727/727241.png',
    );
  }

  Widget _buildPlaceholderArt() {
    return Container(
      color: Colors.grey[300],
      child: const Icon(Icons.music_note, size: 64, color: Colors.grey),
    );
  }

  Future<void> _playNextTrack() async {
    if (widget.audioFiles.length > 1 &&
        _currentTrackIndex < widget.audioFiles.length - 1) {
      await _player.seekToNext();
    }
  }

  Future<void> _playPreviousTrack() async {
    final position = await _player.position;

    if (_isFirstBackPress && position.inSeconds > 3) {
      await _player.seek(Duration.zero);
      setState(() => _isFirstBackPress = false);
    } else {
      if (widget.audioFiles.length > 1 && _currentTrackIndex > 0) {
        await _player.seekToPrevious();
      } else {
        await _player.seek(Duration.zero);
      }
    }
  }

  Future<void> _seekBackward() async {
    try {
      final position = await _player.position;
      final newPosition = position - const Duration(seconds: 15);
      await _player.seek(
        newPosition > Duration.zero ? newPosition : Duration.zero,
      );
    } catch (e) {
      debugPrint('Ошибка перемотки назад: $e');
    }
  }

  Future<void> _seekForward() async {
    try {
      final position = await _player.position;
      final duration = await _player.duration ?? Duration.zero;
      final newPosition = position + const Duration(seconds: 15);
      await _player.seek(newPosition < duration ? newPosition : duration);
    } catch (e) {
      debugPrint('Ошибка перемотки вперед: $e');
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  String _getCurrentTrackTitle() {
    if (widget.audioFiles.isNotEmpty &&
        _currentTrackIndex < widget.audioFiles.length) {
      return widget.audioFiles[_currentTrackIndex].name;
    }
    return widget.title;
  }

  String _formatDuration(Duration duration) {
    String twoDigits(int n) => n.toString().padLeft(2, '0');
    final minutes = duration.inMinutes.remainder(60);
    final seconds = duration.inSeconds.remainder(60);
    return '${twoDigits(minutes)}:${twoDigits(seconds)}';
  }

  @override
  Widget build(BuildContext context) {
    final hasMultipleTracks = widget.audioFiles.length > 1;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_getCurrentTrackTitle(), overflow: TextOverflow.ellipsis),
            if (hasMultipleTracks)
              Text(
                '${_currentTrackIndex + 1} из ${widget.audioFiles.length}',
                style: const TextStyle(fontSize: 12),
              ),
          ],
        ),
      ),
      body:
          _loading
              ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Загрузка плейлиста...'),
                  ],
                ),
              )
              : _error != null
              ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.error, size: 64, color: Colors.red),
                    const SizedBox(height: 16),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16),
                    ),
                    const SizedBox(height: 16),
                    ElevatedButton(
                      onPressed: _init,
                      child: const Text('Попробовать снова'),
                    ),
                  ],
                ),
              )
              : _ready
              ? StreamBuilder<PlayerState>(
                stream: _player.playerStateStream,
                builder: (context, snapshot) {
                  final playerState = snapshot.data;
                  final processingState = playerState?.processingState;
                  final playing = playerState?.playing ?? false;

                  if (processingState == ProcessingState.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  return StreamBuilder<Duration>(
                    stream: _player.positionStream,
                    builder: (context, positionSnapshot) {
                      final position = positionSnapshot.data ?? Duration.zero;
                      final duration = _player.duration ?? Duration.zero;

                      return Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          // Обложка
                          Container(
                            width: 250,
                            height: 250,
                            margin: const EdgeInsets.only(bottom: 24),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child:
                                  _albumArt != null
                                      ? Image(
                                        image: _albumArt!,
                                        fit: BoxFit.cover,
                                        errorBuilder: (
                                          context,
                                          error,
                                          stackTrace,
                                        ) {
                                          return _buildPlaceholderArt();
                                        },
                                      )
                                      : _buildPlaceholderArt(),
                            ),
                          ),

                          Text(
                            _getCurrentTrackTitle(),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),

                          if (hasMultipleTracks)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(
                                'Трек ${_currentTrackIndex + 1} из ${widget.audioFiles.length}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                ),
                              ),
                            ),

                          const SizedBox(height: 32),

                          // Ползунок
                          Column(
                            children: [
                              Slider(
                                min: 0,
                                max: duration.inMilliseconds.toDouble(),
                                value:
                                    position.inMilliseconds
                                        .clamp(0, duration.inMilliseconds)
                                        .toDouble(),
                                onChanged: (value) {
                                  _player.seek(
                                    Duration(milliseconds: value.toInt()),
                                  );
                                },
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(_formatDuration(position)),
                                    Text(_formatDuration(duration)),
                                  ],
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 32),

                          // Кнопки управления
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.skip_previous, size: 36),
                                onPressed:
                                    hasMultipleTracks
                                        ? _playPreviousTrack
                                        : null,
                                tooltip: 'Предыдущий трек',
                              ),
                              IconButton(
                                icon: const Icon(Icons.replay_10, size: 36),
                                onPressed: _seekBackward,
                                tooltip: 'На 15 секунд назад',
                              ),
                              IconButton(
                                icon: Icon(
                                  playing
                                      ? Icons.pause_circle_filled
                                      : Icons.play_circle_filled,
                                  size: 48,
                                  color: Colors.blue,
                                ),
                                onPressed: () {
                                  playing ? _player.pause() : _player.play();
                                },
                                tooltip: playing ? 'Пауза' : 'Воспроизвести',
                              ),
                              IconButton(
                                icon: const Icon(Icons.forward_10, size: 36),
                                onPressed: _seekForward,
                                tooltip: 'На 15 секунд вперед',
                              ),
                              IconButton(
                                icon: const Icon(Icons.skip_next, size: 36),
                                onPressed:
                                    hasMultipleTracks ? _playNextTrack : null,
                                tooltip: 'Следующий трек',
                              ),
                            ],
                          ),
                        ],
                      );
                    },
                  );
                },
              )
              : const Center(child: Text('Ошибка загрузки аудио')),
    );
  }
}
