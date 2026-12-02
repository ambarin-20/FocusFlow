import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/utils/time_utils.dart';
import '../../models/exam_model.dart';

enum CountdownLevel { urgent, soon, normal, past }

class Countdown {
  const Countdown(this.text, this.level);

  final String text;
  final CountdownLevel level;
}

/// "2h 15m", "Tomorrow", "5d left" or "Finished" (real time, no fake data).
Countdown countdownFor(DateTime examDate, DateTime now) {
  final diff = examDate.difference(now);
  if (diff.inSeconds <= 0) {
    return const Countdown('Finished', CountdownLevel.past);
  }
  if (diff.inHours < 24) {
    if (diff.inMinutes < 60) {
      return Countdown('${diff.inMinutes}m left', CountdownLevel.urgent);
    }
    return Countdown(
      '${diff.inHours}h ${diff.inMinutes % 60}m',
      CountdownLevel.urgent,
    );
  }
  final days = startOfDay(examDate).difference(startOfDay(now)).inDays;
  if (days <= 1) return const Countdown('Tomorrow', CountdownLevel.urgent);
  final level = days <= 3
      ? CountdownLevel.urgent
      : (days <= 7 ? CountdownLevel.soon : CountdownLevel.normal);
  return Countdown('${days}d left', level);
}

Color countdownColor(CountdownLevel level, ColorScheme scheme) {
  switch (level) {
    case CountdownLevel.urgent:
      return scheme.error;
    case CountdownLevel.soon:
      return const Color(0xFFF59E0B);
    case CountdownLevel.normal:
      return scheme.primary;
    case CountdownLevel.past:
      return scheme.outline;
  }
}

/// "Fri, 20 Nov · 9:00 AM".
String examWhenLabel(DateTime date) =>
    DateFormat('EEE, d MMM · h:mm a').format(date);

String preparationLabel(PreparationStatus status) {
  switch (status) {
    case PreparationStatus.notStarted:
      return 'Not started';
    case PreparationStatus.inProgress:
      return 'In progress';
    case PreparationStatus.ready:
      return 'Ready';
  }
}

Color preparationColor(PreparationStatus status, ColorScheme scheme) {
  switch (status) {
    case PreparationStatus.notStarted:
      return scheme.outline;
    case PreparationStatus.inProgress:
      return const Color(0xFF1E88E5);
    case PreparationStatus.ready:
      return const Color(0xFF2E9E5B);
  }
}