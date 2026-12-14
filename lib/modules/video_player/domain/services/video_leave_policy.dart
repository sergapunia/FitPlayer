/// Уход с fullscreen-видео: жест назад и системная «Назад» закрывают ролик.
/// Мини-плеер остаётся только после явного сворачивания.
bool shouldStopVideoWhenLeavingFullscreen({required bool keepMiniPlayer}) {
  return !keepMiniPlayer;
}
