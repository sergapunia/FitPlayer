class DateService {
  static int daysUntil(DateTime dateStart, DateTime targetDate) {
    final difference = targetDate.difference(dateStart);
    return difference.inDays;
  }

  static Duration timeUntil(DateTime targetDate) {
    final now = DateTime.now();
    return targetDate.difference(now);
  }

  static String formatDateHourAndMinutes(DateTime time) {
    return "${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}";
  }

  static String formatToDate(DateTime time) {
    return "${time.day}.${time.month}.${time.year}";
  }
}
