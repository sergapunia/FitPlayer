import 'package:fitplayer_flutter/modules/media_service/domain/services/download_completion.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const completion = DownloadCompletion();

  test('готовый файл с известным размером', () {
    expect(
      completion.isComplete(existingBytes: 100, expectedSize: 100),
      isTrue,
    );
    expect(
      completion.isComplete(existingBytes: 40, expectedSize: 100),
      isFalse,
    );
  });

  test('неизвестный размер: любой ненулевой файл считается готовым', () {
    expect(
      completion.isComplete(existingBytes: 12, expectedSize: 0),
      isTrue,
    );
  });

  test('стрим без байт — ошибка', () {
    expect(
      completion.matchesExpected(
        receivedBytes: 0,
        contentLength: 0,
        expectedSize: 0,
      ),
      isFalse,
    );
  });

  test('несовпадение content-length — ошибка', () {
    expect(
      completion.matchesExpected(
        receivedBytes: 50,
        contentLength: 100,
        expectedSize: 0,
      ),
      isFalse,
    );
  });

  test('206 resume: полный размер = offset + content-length', () {
    expect(
      completion.totalKnown(
        isPartial: true,
        resumeFrom: 40,
        contentLength: 60,
      ),
      100,
    );
    expect(
      completion.matchesExpected(
        receivedBytes: 100,
        contentLength: 100,
        expectedSize: 100,
      ),
      isTrue,
    );
  });

  test('200 вместо 206: content-length это полный файл', () {
    expect(
      completion.totalKnown(
        isPartial: false,
        resumeFrom: 40,
        contentLength: 100,
      ),
      100,
    );
  });
}
