import 'package:fitplayer_flutter/modules/video_player/domain/services/video_leave_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('свайп и системный назад закрывают fullscreen-видео', () {
    expect(
      shouldStopVideoWhenLeavingFullscreen(keepMiniPlayer: false),
      isTrue,
    );
  });

  test('явное сворачивание оставляет мини-плеер', () {
    expect(
      shouldStopVideoWhenLeavingFullscreen(keepMiniPlayer: true),
      isFalse,
    );
  });
}
