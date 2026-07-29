import 'dart:io';

enum DownloadYandexOutcome { success, noPermission, error, cancelled }

class DownloadYandexResult {
  final DownloadYandexOutcome outcome;
  final File? file;
  final String? message;

  const DownloadYandexResult({
    required this.outcome,
    this.file,
    this.message,
  });

  const DownloadYandexResult.success(File this.file)
      : outcome = DownloadYandexOutcome.success,
        message = null;

  const DownloadYandexResult.noPermission()
      : outcome = DownloadYandexOutcome.noPermission,
        file = null,
        message = 'Нет разрешения на хранилище';

  const DownloadYandexResult.error(String this.message)
      : outcome = DownloadYandexOutcome.error,
        file = null;

  const DownloadYandexResult.cancelled()
      : outcome = DownloadYandexOutcome.cancelled,
        file = null,
        message = 'Загрузка отменена';
}
