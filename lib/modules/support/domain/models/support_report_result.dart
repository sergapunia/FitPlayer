class SupportReportResult {
  final bool success;
  final String message;
  final int sent;

  const SupportReportResult({
    required this.success,
    required this.message,
    this.sent = 0,
  });
}
