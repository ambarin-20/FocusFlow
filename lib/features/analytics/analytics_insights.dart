import '../../core/utils/time_utils.dart';
import '../../models/study_session_model.dart';

const int heatmapWeeks = 16;
const int minSessionsForFocusWindow = 3;

/// Minutes of completed focus per calendar day.
Map<DateTime, int> minutesPerDay(Iterable<StudySessionModel> sessions) {
  final result = <DateTime, int>{};
  for (final s in sessions) {
    final day = startOfDay(s.startTime);
    result[day] = (result[day] ?? 0) + s.durationMinutes;
  }
  return result;
}

/// Monday of the first heatmap column (the grid ends with the current week).
DateTime heatmapStart(DateTime today) {
  final day = startOfDay(today);
  final monday = addDays(day, -(day.weekday - 1));
  return addDays(monday, -(heatmapWeeks - 1) * 7);
}

/// 0 = nothing studied, 4 = daily goal reached.
int heatLevel(int minutes, int goalMinutes) {
  if (minutes <= 0) return 0;
  final goal = goalMinutes <= 0 ? 120 : goalMinutes;
  final ratio = minutes / goal;
  if (ratio >= 1) return 4;
  if (ratio >= 0.6) return 3;
  if (ratio >= 0.3) return 2;
  return 1;
}

class HeatmapSummary {
  const HeatmapSummary({
    required this.totalDays,
    required this.activeDays,
    required this.totalMinutes,
    required this.longestStreak,
    required this.bestDay,
    required this.bestDayMinutes,
  });

  final int totalDays;
  final int activeDays;
  final int totalMinutes;
  final int longestStreak;
  final DateTime? bestDay;
  final int bestDayMinutes;
}

HeatmapSummary summarizeHeatmap(
  Map<DateTime, int> dayMinutes, {
  required DateTime from,
  required DateTime to,
}) {
  var totalDays = 0;
  var active = 0;
  var total = 0;
  var streak = 0;
  var longest = 0;
  var best = 0;
  DateTime? bestDay;
  final end = startOfDay(to);
  for (var d = startOfDay(from); !d.isAfter(end); d = addDays(d, 1)) {
    totalDays++;
    final m = dayMinutes[d] ?? 0;
    if (m > 0) {
      active++;
      total += m;
      streak++;
      if (streak > longest) longest = streak;
      if (m > best) {
        best = m;
        bestDay = d;
      }
    } else {
      streak = 0;
    }
  }
  return HeatmapSummary(
    totalDays: totalDays,
    activeDays: active,
    totalMinutes: total,
    longestStreak: longest,
    bestDay: bestDay,
    bestDayMinutes: best,
  );
}

String hourLabel(int hour24) {
  final h = hour24 % 24;
  final suffix = h >= 12 ? 'PM' : 'AM';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12 $suffix';
}

class FocusWindow {
  const FocusWindow({
    required this.hourMinutes,
    required this.startHour,
    required this.sharePercent,
    required this.sessionCount,
  });

  /// Focus minutes for each hour of the day (24 values).
  final List<int> hourMinutes;

  /// First hour of the best 2-hour window (0-22).
  final int startHour;
  final int sharePercent;
  final int sessionCount;

  int get endHour => startHour + 2;

  bool containsHour(int hour) => hour == startHour || hour == startHour + 1;
}

/// Finds the 2-hour window with the most focus minutes.
/// Returns null until there are enough real sessions.
FocusWindow? bestFocusWindow(Iterable<StudySessionModel> sessions) {
  final list = sessions.where((s) => s.durationMinutes > 0).toList();
  if (list.length < minSessionsForFocusWindow) return null;

  final hours = List<int>.filled(24, 0);
  for (final s in list) {
    var cursor = s.startTime;
    var remaining = s.durationMinutes;
    while (remaining > 0) {
      final leftInHour = 60 - cursor.minute;
      final take = remaining < leftInHour ? remaining : leftInHour;
      hours[cursor.hour] += take;
      remaining -= take;
      cursor = cursor.add(Duration(minutes: take));
    }
  }

  final total = hours.fold<int>(0, (a, b) => a + b);
  if (total <= 0) return null;

  var bestStart = 0;
  var bestSum = -1;
  for (var h = 0; h <= 22; h++) {
    final sum = hours[h] + hours[h + 1];
    if (sum > bestSum) {
      bestSum = sum;
      bestStart = h;
    }
  }
  return FocusWindow(
    hourMinutes: hours,
    startHour: bestStart,
    sharePercent: ((bestSum / total) * 100).round(),
    sessionCount: list.length,
  );
}
