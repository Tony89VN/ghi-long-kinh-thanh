import '../models/study_session.dart';

class DayActivity {
  const DayActivity({
    required this.date,
    required this.count,
  });

  final DateTime date;
  final int count;
}

class StreakSummary {
  const StreakSummary({
    required this.currentStreak,
    required this.longestStreak,
    required this.reviewsToday,
    required this.lastSevenDays,
  });

  final int currentStreak;
  final int longestStreak;
  final int reviewsToday;
  final List<DayActivity> lastSevenDays;
}

class StreakCalculator {
  StreakCalculator._();

  static DateTime _dateOnly(DateTime dt) => DateTime(dt.year, dt.month, dt.day);

  static StreakSummary calculate(
    List<StudySession> sessions, {
    DateTime? now,
  }) {
    final today = _dateOnly(now ?? DateTime.now());
    final countsByDay = <DateTime, int>{};

    for (final s in sessions) {
      final day = _dateOnly(s.completedAt);
      countsByDay[day] = (countsByDay[day] ?? 0) + 1;
    }

    final reviewsToday = countsByDay[today] ?? 0;

    // Tính chuỗi hiện tại: bắt đầu từ hôm nay nếu có học, hoặc hôm qua nếu hôm nay chưa kịp học.
    var currentStreak = 0;
    var cursor = countsByDay.containsKey(today)
        ? today
        : today.subtract(const Duration(days: 1));
    while (countsByDay.containsKey(cursor)) {
      currentStreak += 1;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    // Tính kỷ lục dài nhất qua toàn bộ lịch sử.
    final sortedDays = countsByDay.keys.toList()..sort();
    var longestStreak = 0;
    var running = 0;
    DateTime? prev;
    for (final day in sortedDays) {
      if (prev != null && day.difference(prev).inDays == 1) {
        running += 1;
      } else {
        running = 1;
      }
      if (running > longestStreak) longestStreak = running;
      prev = day;
    }

    final lastSevenDays = [
      for (int i = 6; i >= 0; i--)
        DayActivity(
          date: today.subtract(Duration(days: i)),
          count: countsByDay[today.subtract(Duration(days: i))] ?? 0,
        ),
    ];

    return StreakSummary(
      currentStreak: currentStreak,
      longestStreak: longestStreak,
      reviewsToday: reviewsToday,
      lastSevenDays: lastSevenDays,
    );
  }
}
