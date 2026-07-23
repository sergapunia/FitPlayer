import 'dart:async';
import 'package:flutter/material.dart';
import '../../../modules/audio_player/domain/use_case/player_manager.dart';

// Use a shared singleton instance from PlayerManager
final playerManager = PlayerManager();

class MiniPlayer extends StatefulWidget {
  const MiniPlayer({super.key});

  @override
  State<MiniPlayer> createState() => _MiniPlayerState();
}

class _MiniPlayerState extends State<MiniPlayer> {
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<bool>? _playingSubscription;
  StreamSubscription<Duration?>? _durationSubscription;

  @override
  void initState() {
    super.initState();
    _initializeSubscriptions();
  }

  void _initializeSubscriptions() {
    // Проверяем, что player инициализирован перед подпиской
    if (playerManager.isPlayerInitialized) {
      _positionSubscription = playerManager.player.positionStream.listen(
        (_) {
          if (mounted) setState(() {});
        },
        onError: (error) {
          debugPrint('Ошибка в positionStream: $error');
        },
      );

      _playingSubscription = playerManager.player.playingStream.listen(
        (playing) {
          playerManager.setPlaying(playing);
          if (mounted) setState(() {});
        },
        onError: (error) {
          debugPrint('Ошибка в playingStream: $error');
        },
      );

      _durationSubscription = playerManager.player.durationStream.listen(
        (_) {
          if (mounted) setState(() {});
        },
        onError: (error) {
          debugPrint('Ошибка в durationStream: $error');
        },
      );
    } else {
      // Если player не инициализирован, пытаемся подписаться позже
      Future.delayed(
        const Duration(milliseconds: 100),
        _initializeSubscriptions,
      );
    }
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    _playingSubscription?.cancel();
    _durationSubscription?.cancel();
    super.dispose();
  }

  // Removed unused _seekToPosition

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final hasMultipleTracks = playerManager.audioFilesCount > 1;

    // Если player не инициализирован, не показываем мини-плеер
    if (!playerManager.isPlayerInitialized) {
      return const SizedBox.shrink();
    }

    return Container(
      height: 70,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Colors.grey.shade300)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Прогресс-бар
          StreamBuilder<Duration?>(
            stream: playerManager.player.durationStream,
            builder: (context, durationSnapshot) {
              final duration = durationSnapshot.data ?? Duration.zero;
              return StreamBuilder<Duration>(
                stream: playerManager.player.positionStream,
                builder: (context, positionSnapshot) {
                  final position = positionSnapshot.data ?? Duration.zero;
                  final progressValue =
                      duration.inMilliseconds > 0
                          ? position.inMilliseconds / duration.inMilliseconds
                          : 0.0;

                  return SizedBox(
                    height: 2,
                    child: LinearProgressIndicator(
                      value: progressValue,
                      backgroundColor: Colors.grey[300],
                      valueColor: AlwaysStoppedAnimation(Colors.blue[700]!),
                    ),
                  );
                },
              );
            },
          ),

          // Основная часть мини-плеера
          Expanded(
            child: Row(
              children: [
                // Обложка трека
                Container(
                  width: 50,
                  height: 50,
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(6),
                    color: Colors.grey[300],
                    image: const DecorationImage(
                      image: NetworkImage(
                        'https://cdn-icons-png.flaticon.com/512/727/727241.png',
                      ),
                      fit: BoxFit.cover,
                    ),
                  ),
                ),

                // Информация о треке и управление
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Название трека
                      Text(
                        playerManager.currentTitle,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(height: 2),

                      // Время воспроизведения
                      StreamBuilder<Duration?>(
                        stream: playerManager.player.durationStream,
                        builder: (context, durationSnapshot) {
                          final duration =
                              durationSnapshot.data ?? Duration.zero;
                          return StreamBuilder<Duration>(
                            stream: playerManager.player.positionStream,
                            builder: (context, positionSnapshot) {
                              final position =
                                  positionSnapshot.data ?? Duration.zero;
                              return Text(
                                '${_formatDuration(position)} / ${_formatDuration(duration)}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),

                // Кнопки управления
                Row(
                  children: [
                    // Кнопка предыдущий трек
                    if (hasMultipleTracks)
                      IconButton(
                        icon: const Icon(Icons.skip_previous, size: 24),
                        onPressed: playerManager.seekToPrevious,
                        tooltip: 'Предыдущий трек',
                      ),

                    // Кнопка play/pause
                    IconButton(
                      icon: Icon(
                        playerManager.isPlaying
                            ? Icons.pause
                            : Icons.play_arrow,
                        size: 28,
                        color: Colors.blue[700],
                      ),
                      onPressed: playerManager.togglePlayPause,
                      tooltip:
                          playerManager.isPlaying ? 'Пауза' : 'Воспроизвести',
                    ),

                    // Кнопка следующий трек
                    if (hasMultipleTracks)
                      IconButton(
                        icon: const Icon(Icons.skip_next, size: 24),
                        onPressed: playerManager.seekToNext,
                        tooltip: 'Следующий трек',
                      ),

                    // Кнопка закрытия
                    IconButton(
                      icon: const Icon(
                        Icons.close,
                        size: 22,
                        color: Colors.grey,
                      ),
                      onPressed: playerManager.hideMiniPlayer,
                      tooltip: 'Закрыть',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
