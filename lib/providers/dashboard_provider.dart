import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/time_utils.dart';
import '../models/study_session_model.dart';
import '../repositories/study_repository.dart';

class DashboardProvider extends ChangeNotifier {
  DashboardProvider({StudyRepository? repository})
      : _repository = repository ?? StudyRepository();

  final StudyRepository _repository;

  /// How far back sessions are loaded. The streak can count up to this many days.
  static const int _historyDays = 60;

  StreamSubscription<List<StudySessionModel>>? _subscription;
  String? _uid;
  List<StudySessionModel> _sessions = const [];
  bool _isLoading = false;
  String? _error;

  bool get isLoading => _isLoading;
  String? get error => _error;

  /// Called by the ProxyProvider whenever the logged-in user changes.
  /// It does not notify listeners because it runs during the build phase.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _sessions = const [];
    _error = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    final since = addDays(startOfDay(DateTime.now()), -_historyDays);
    _subscription = _repository.watchSessionsSince(uid, since).listen(
          (sessions) {
        _sessions = sessions;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Study sessions stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your study data. Check your connection.';
        notifyListeners();
      },
    );
  }

  void retry() {
    final uid = _uid;
    _uid = null;
    bindUser(uid);
    notifyListeners();
  }

  Iterable<StudySessionModel> get _focusSessions =>
      _sessions.where((s) => s.isCompletedFocus);

  /// Completed focus minutes since midnight today.
  int get todayMinutes {
    final today = startOfDay(DateTime.now());
    return _focusSessions
        .where((s) => !s.startTime.isBefore(today))
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
  }

  bool get studiedToday => todayMinutes > 0;
  /// Number of completed focus sessions since midnight today.
  int get todaySessions {
    final today = startOfDay(DateTime.now());
    return _focusSessions.where((s) => !s.startTime.isBefore(today)).length;
  }

  /// Monday of the current week (the week runs Monday to Sunday).
  DateTime get weekStart {
    final today = startOfDay(DateTime.now());
    return addDays(today, -(today.weekday - 1));
  }

  /// Completed focus minutes for each day of this week, Monday first.
  List<int> get weekMinutes {
    final byDay = <DateTime, int>{};
    for (final s in _focusSessions) {
      final day = startOfDay(s.startTime);
      byDay[day] = (byDay[day] ?? 0) + s.durationMinutes;
    }
    final start = weekStart;
    return [for (var i = 0; i < 7; i++) byDay[addDays(start, i)] ?? 0];
  }

  int get weekTotalMinutes => weekMinutes.fold<int>(0, (a, b) => a + b);

  /// Today's completed focus minutes per subject id.
  /// Sessions without a subject are grouped under the `null` key.
  Map<String?, int> get todayMinutesBySubject {
    final today = startOfDay(DateTime.now());
    final result = <String?, int>{};
    for (final s in _focusSessions) {
      if (s.startTime.isBefore(today) || s.durationMinutes <= 0) continue;
      result[s.subjectId] = (result[s.subjectId] ?? 0) + s.durationMinutes;
    }
    return result;
  }

  /// Consecutive days with at least one completed focus session.
  /// Today is not required yet: the streak stays alive until the day ends.
  int get streak {
    final studyDays = _focusSessions
        .where((s) => s.durationMinutes > 0)
        .map((s) => startOfDay(s.startTime))
        .toSet();

    var cursor = startOfDay(DateTime.now());
    if (!studyDays.contains(cursor)) cursor = addDays(cursor, -1);

    var count = 0;
    while (studyDays.contains(cursor)) {
      count++;
      cursor = addDays(cursor, -1);
    }
    return count;
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}