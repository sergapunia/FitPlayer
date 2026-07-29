import 'package:fitplayer_flutter/modules/audio_player/domain/services/track_delay_settings.dart';
import 'package:flutter_riverpod/legacy.dart';

final trackDelayProvider =
    StateNotifierProvider<TrackDelayNotifier, Duration>(
  (ref) => TrackDelayNotifier(),
);

class TrackDelayNotifier extends StateNotifier<Duration> {
  TrackDelayNotifier() : super(TrackDelaySettings.load());

  Future<void> setDelay(Duration delay) async {
    await TrackDelaySettings.save(delay);
    state = TrackDelaySettings.load();
  }
}
