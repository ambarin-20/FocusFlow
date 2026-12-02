import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/utils/time_utils.dart';
import '../models/achievement_model.dart';
import '../models/exam_model.dart';
import '../models/note_model.dart';
import '../models/study_session_model.dart';
import '../models/task_model.dart';
import '../repositories/gamification_repository.dart';
import '../repositories/study_repository.dart';

typedef StudySessionList = List<StudySessionModel>;
typedef UnlockedRecordMap = Map<String, UnlockedAchievementRecord>;
typedef NullableGoalValue = int?;

class GamificationProvider extends ChangeNotifier {
  GamificationProvider({
    GamificationRepository? repository,
    StudyRepository? studyRepository,
  })  : _repository = repository ?? GamificationRepository(),
        _studyRepository = studyRepository ?? StudyRepository();

  static const int xpPerLevel = 250;

  final GamificationRepository _repository;
  final StudyRepository _studyRepository;

  StreamSubscription<StudySessionList>? _sessionSub;
  StreamSubscription<UnlockedRecordMap>? _unlockedSub;
  StreamSubscription<NullableGoalValue>? _weeklyGoalSub;

  String? _uid;
  int _dailyGoalMinutes = 120;
  int? _customWeeklyGoalMinutes;

  List<StudySessionModel> _sessions = const [];
  List<TaskModel> _tasks = const [];
  List<ExamModel> _exams = const [];
  List<NoteModel> _notes = const [];
  Map<String, UnlockedAchievementRecord> _unlocked = const {};
  final Set<String> _pendingUnlocks = <String>{};

  bool _isLoading = false;
  bool _isSavingGoals = false;
  String? _error;
  String? _actionError;

  bool get isLoading => _isLoading;
  bool get isSavingGoals => _isSavingGoals;
  String? get error => _error;
  String? get actionError => _actionError;

  int get dailyGoalMinutes => _dailyGoalMinutes;
  int get weeklyGoalMinutes =>
      _customWeeklyGoalMinutes ?? (_dailyGoalMinutes * 5);

  Iterable<StudySessionModel> get _focusSessions =>
      _sessions.where((s) => s.isCompletedFocus && s.durationMinutes > 0);

  List<StudySessionModel> get focusSessions =>
      _focusSessions.toList(growable: false);

  int get totalFocusMinutes =>
      _focusSessions.fold<int>(0, (sum, s) => sum + s.durationMinutes);

  int get totalFocusSessions => _focusSessions.length;

  int get todayMinutes {
    final today = startOfDay(DateTime.now());
    return _focusSessions
        .where((s) => !s.startTime.isBefore(today))
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
  }

  int get weekMinutes {
    final today = startOfDay(DateTime.now());
    final weekStart = addDays(today, -(today.weekday - 1));
    return _focusSessions
        .where((s) => !s.startTime.isBefore(weekStart))
        .fold<int>(0, (sum, s) => sum + s.durationMinutes);
  }

  int get currentStreak {
    final studyDays =
    _focusSessions.map((s) => startOfDay(s.startTime)).toSet();
    var cursor = startOfDay(DateTime.now());
    if (!studyDays.contains(cursor)) cursor = addDays(cursor, -1);

    var count = 0;
    while (studyDays.contains(cursor)) {
      count++;
      cursor = addDays(cursor, -1);
    }
    return count;
  }

  int get longestStreak {
    final sortedDays =
    _focusSessions.map((s) => startOfDay(s.startTime)).toSet().toList()
      ..sort();
    if (sortedDays.isEmpty) return 0;

    var best = 1;
    var run = 1;
    for (var i = 1; i < sortedDays.length; i++) {
      if (sortedDays[i].difference(sortedDays[i - 1]).inDays == 1) {
        run++;
        if (run > best) best = run;
      } else {
        run = 1;
      }
    }
    return best;
  }

  int get completedTasksCount => _tasks.where((t) => t.isCompleted).length;

  int get readyExamsCount => _exams
      .where(
        (e) =>
    e.checklistTotal > 0 &&
        e.preparationStatus == PreparationStatus.ready,
  )
      .length;

  int get notesCount => _notes.length;

  List<AchievementProgress> get achievements {
    final dailyMet =
    _dailyGoalMinutes > 0 && todayMinutes >= _dailyGoalMinutes ? 1 : 0;
    final weeklyMet =
    weeklyGoalMinutes > 0 && weekMinutes >= weeklyGoalMinutes ? 1 : 0;
    final bestStreak =
    longestStreak > currentStreak ? longestStreak : currentStreak;

    int valueFor(String id) {
      switch (id) {
        case 'first_focus':
          return totalFocusSessions;
        case 'deep_diver':
        case 'marathon_mind':
          return totalFocusMinutes;
        case 'streak_3':
        case 'streak_7':
          return bestStreak;
        case 'daily_champion':
          return dailyMet;
        case 'weekly_warrior':
          return weeklyMet;
        case 'task_finisher':
          return completedTasksCount;
        case 'knowledge_keeper':
          return notesCount;
        case 'exam_conqueror':
          return readyExamsCount;
        default:
          return 0;
      }
    }

    return [
      for (final def in AchievementDefinition.catalog)
        AchievementProgress(
          definition: def,
          currentValue: valueFor(def.id),
          record: _unlocked[def.id],
        ),
    ];
  }

  int get unlockedCount => achievements.where((a) => a.isUnlocked).length;

  int get totalXp {
    final focusXp = totalFocusMinutes;
    final taskXp = completedTasksCount * 30;
    final noteXp = notesCount * 20;
    final examXp = readyExamsCount * 50;
    final badgeXp = achievements
        .where((a) => a.isUnlocked)
        .fold<int>(
      0,
          (sum, a) => sum + (a.record?.xpAwarded ?? a.definition.xpReward),
    );
    return focusXp + taskXp + noteXp + examXp + badgeXp;
  }

  int get level => (totalXp ~/ xpPerLevel) + 1;

  int get xpInCurrentLevel => totalXp % xpPerLevel;

  double get levelProgress => (xpInCurrentLevel / xpPerLevel).clamp(0.0, 1.0);

  String get rankTitle {
    if (level >= 11) return 'Grand Focus Legend';
    if (level >= 8) return 'Academic Master';
    if (level >= 5) return 'Deep Work Strategist';
    if (level >= 3) return 'Consistent Scholar';
    return 'Focused Starter';
  }

  void bind({
    required String? uid,
    required int dailyGoalMinutes,
    required List<TaskModel> tasks,
    required List<ExamModel> exams,
    required List<NoteModel> notes,
  }) {
    _dailyGoalMinutes = dailyGoalMinutes;
    _tasks = tasks;
    _exams = exams;
    _notes = notes;

    if (uid != _uid) {
      _sessionSub?.cancel();
      _unlockedSub?.cancel();
      _weeklyGoalSub?.cancel();
      _uid = uid;
      _sessions = const [];
      _unlocked = const {};
      _pendingUnlocks.clear();
      _customWeeklyGoalMinutes = null;
      _error = null;

      if (uid == null) {
        _isLoading = false;
        return;
      }

      _isLoading = true;
      _sessionSub = _studyRepository.watchAllSessions(uid).listen(
            (items) {
          _sessions = items;
          _isLoading = false;
          _error = null;
          _evaluateAndPersistUnlocks();
          notifyListeners();
        },
        onError: (Object e) {
          debugPrint('Gamification sessions stream failed: $e');
          _isLoading = false;
          _error = 'Could not load study progress.';
          notifyListeners();
        },
      );

      _unlockedSub = _repository.watchUnlocked(uid).listen(
            (records) {
          _unlocked = records;
          _evaluateAndPersistUnlocks();
          notifyListeners();
        },
        onError: (Object e) {
          debugPrint('Achievements stream failed: $e');
        },
      );

      _weeklyGoalSub = _repository.watchWeeklyGoal(uid).listen((goal) {
        _customWeeklyGoalMinutes = goal;
        notifyListeners();
      });
    } else if (uid != null) {
      _evaluateAndPersistUnlocks();
    }
  }

  void _evaluateAndPersistUnlocks() {
    final uid = _uid;
    if (uid == null || _isLoading) return;

    final newlyQualified = <AchievementDefinition>[];
    for (final item in achievements) {
      final id = item.definition.id;
      if (item.currentValue >= item.definition.target &&
          !_unlocked.containsKey(id) &&
          !_pendingUnlocks.contains(id)) {
        _pendingUnlocks.add(id);
        newlyQualified.add(item.definition);
      }
    }

    if (newlyQualified.isNotEmpty) {
      _repository.unlockAchievements(uid, newlyQualified).catchError((Object e) {
        for (final d in newlyQualified) {
          _pendingUnlocks.remove(d.id);
        }
        debugPrint('Unlocking achievements failed: $e');
      });
    }
  }

  Future<bool> updateStudyGoals({
    required int dailyMinutes,
    required int weeklyMinutes,
  }) async {
    final uid = _uid;
    if (uid == null) return false;
    _isSavingGoals = true;
    _actionError = null;
    notifyListeners();
    try {
      await _repository
          .updateGoals(
        uid,
        dailyMinutes: dailyMinutes,
        weeklyMinutes: weeklyMinutes,
      )
          .timeout(const Duration(seconds: 15));
      _dailyGoalMinutes = dailyMinutes;
      _customWeeklyGoalMinutes = weeklyMinutes;
      _evaluateAndPersistUnlocks();
      return true;
    } catch (e) {
      debugPrint('Failed updating study goals: $e');
      _actionError = 'Could not update study goals. Please try again.';
      return false;
    } finally {
      _isSavingGoals = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sessionSub?.cancel();
    _unlockedSub?.cancel();
    _weeklyGoalSub?.cancel();
    super.dispose();
  }
}