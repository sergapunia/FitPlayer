
class DownloadCompletion {
  const DownloadCompletion();

  bool isComplete({
    required int existingBytes,
    required int expectedSize,
  }) {
    if (existingBytes <= 0) return false;
    if (expectedSize <= 0) return true;
    return existingBytes == expectedSize;
  }

  bool matchesExpected({
    required int receivedBytes,
    required int contentLength,
    required int expectedSize,
  }) {
    if (receivedBytes <= 0) return false;
    if (contentLength > 0 && receivedBytes != contentLength) return false;
    if (expectedSize > 0 && receivedBytes != expectedSize) return false;
    return true;
  }


  int totalKnown({
    required bool isPartial,
    required int resumeFrom,
    required int contentLength,
  }) {
    if (isPartial && contentLength > 0) {
      return resumeFrom + contentLength;
    }
    return contentLength;
  }
}
