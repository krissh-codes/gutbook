import 'package:intl/intl.dart';

class DateKey {
  DateKey._();

  static final DateFormat _shortDayMonth = DateFormat('EEE, d MMM');
  static final DateFormat _fullDayMonth = DateFormat('EEEE, d MMMM');
  static final DateFormat _monthYear = DateFormat('MMMM yyyy');
  static final DateFormat _dayMonthShort = DateFormat('d MMM');

  static String fromDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parse(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length != 3) {
      throw FormatException('Invalid dateKey: $dateKey');
    }
    return DateTime(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String addDays(String dateKey, int days) {
    final dt = parse(dateKey);
    return fromDate(DateTime(dt.year, dt.month, dt.day + days));
  }

  static String formatHeaderChip(DateTime date) => _shortDayMonth.format(date);

  static String formatFullDay(DateTime date) => _fullDayMonth.format(date);

  static String formatMonthYear(DateTime date) => _monthYear.format(date);

  static String formatDayMonthShort(DateTime date) =>
      _dayMonthShort.format(date);

  static String formatTimeLower(DateTime dateTime) {
    final hour12 = dateTime.hour % 12 == 0 ? 12 : dateTime.hour % 12;
    final minute = dateTime.minute.toString().padLeft(2, '0');
    final period = dateTime.hour < 12 ? 'am' : 'pm';
    return '$hour12:$minute $period';
  }

  static String formatDateRangeLabel(DateTime start, DateTime end) {
    if (start.year == end.year && start.month == end.month) {
      return '${start.day} – ${DateFormat('d MMM yyyy').format(end)}';
    }
    if (start.year == end.year) {
      return '${DateFormat('d MMM').format(start)} – ${DateFormat('d MMM yyyy').format(end)}';
    }
    return '${DateFormat('d MMM yyyy').format(start)} – ${DateFormat('d MMM yyyy').format(end)}';
  }
}

class StreakCalculator {
  StreakCalculator._();

  /// Computes the active consecutive-day logging streak ending on [todayKey]
  /// (or ending yesterday if [todayKey] is not yet logged).
  static int calculate({
    required Set<String> loggedDateKeys,
    required String todayKey,
  }) {
    if (loggedDateKeys.isEmpty) return 0;

    var cursor = loggedDateKeys.contains(todayKey)
        ? todayKey
        : DateKey.addDays(todayKey, -1);

    if (!loggedDateKeys.contains(cursor)) {
      return 0;
    }

    var streak = 0;
    while (loggedDateKeys.contains(cursor)) {
      streak++;
      cursor = DateKey.addDays(cursor, -1);
    }
    return streak;
  }
}
