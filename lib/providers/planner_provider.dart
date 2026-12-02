import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../core/utils/time_utils.dart';
import '../models/exam_model.dart';
import '../models/study_schedule_model.dart';
import '../models/task_model.dart';
import '../repositories/schedule_repository.dart';
import '../services/study_planner_service.dart';

export '../services/study_planner_service.dart';

class PlannerProvider extends ChangeNotifier {
  PlannerProvider({
    ScheduleRepository? repository,
    StudyPlannerService? plannerService,
  })  : _repository = repository ?? ScheduleRepository(),
        _plannerService = plannerService ?? const StudyPlannerService();

  final ScheduleRepository _repository;
  final StudyPlannerService _plannerService;

  StreamSubscription<List<StudyScheduleModel>>? _subscription;
  String? _uid;
  List<StudyScheduleModel> _schedules = const [];
  List<TaskModel> _tasks = const [];
  List<ExamModel> _exams = const [];

  /// Daily study window (minutes after midnight), set from the profile.
  int _studyStartMinutes = 9 * 60;
  int _studyEndMinutes = 22 * 60;

  DateTime _selectedDate = startOfDay(DateTime.now());
  GeneratedPlan? _draftPlan;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String? _actionError;

  DateTime get selectedDate => _selectedDate;
  List<StudyScheduleModel> get schedules => _schedules;
  GeneratedPlan? get draftPlan => _draftPlan;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  void selectDate(DateTime date) {
    final normalized = startOfDay(date);
    if (normalized == _selectedDate) return;
    _selectedDate = normalized;
    notifyListeners();
  }

  List<StudyScheduleModel> schedulesForDay(DateTime day) {
    final start = startOfDay(day);
    final end = addDays(start, 1);
    final list = _schedules
        .where(
          (s) =>
      s.status != ScheduleStatus.cancelled &&
          !s.startTime.isBefore(start) &&
          s.startTime.isBefore(end),
    )
        .toList()
      ..sort((a, b) => a.startTime.compareTo(b.startTime));
    return list;
  }

  /// "18:30" -> 1110. Returns null when the text is not a valid time.
  static int? parseHm(String? hhmm) {
    if (hhmm == null) return null;
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
      return null;
    }
    return h * 60 + m;
  }

  PlannerConfig defaultConfig() {
    final today = startOfDay(DateTime.now());
    final start = _selectedDate.isBefore(today) ? today : _selectedDate;
    return PlannerConfig(
      startDate: start,
      days: 7,
      blockMinutes: 50,
      dailyStartMinutes: _studyStartMinutes,
      dailyEndMinutes: _studyEndMinutes,
    );
  }

  /// Called by ProxyProvider3 whenever auth, tasks, or exams change.
  void bindUser({
    required String? uid,
    required List<TaskModel> tasks,
    required List<ExamModel> exams,
    int? studyStartMinutes,
    int? studyEndMinutes,
  }) {
    _tasks = tasks;
    _exams = exams;
    if (studyStartMinutes != null &&
        studyEndMinutes != null &&
        studyEndMinutes - studyStartMinutes >= 60) {
      _studyStartMinutes = studyStartMinutes;
      _studyEndMinutes = studyEndMinutes;
    }

    if (uid == _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _schedules = const [];
    _draftPlan = null;
    _error = null;
    _actionError = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _subscription = _repository.watchSchedules(uid).listen(
          (items) {
        _schedules = items;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Schedules stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your schedule. Check your connection.';
        notifyListeners();
      },
    );
  }

  void retry() {
    final uid = _uid;
    _uid = null;
    bindUser(uid: uid, tasks: _tasks, exams: _exams);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // Smart Rule-Based Plan Generation & Review (FR-05)
  // ---------------------------------------------------------------------------

  void generateDraftPlan([PlannerConfig? config]) {
    _actionError = null;
    _draftPlan = _plannerService.generatePlan(
      config: config ?? defaultConfig(),
      tasks: _tasks,
      exams: _exams,
      existingSchedules: _schedules,
    );
    notifyListeners();
  }

  void removeDraftSuggestion(String tempId) {
    final current = _draftPlan;
    if (current == null) return;
    _draftPlan = GeneratedPlan(
      suggestions:
      current.suggestions.where((s) => s.tempId != tempId).toList(),
      conflicts: current.conflicts,
    );
    notifyListeners();
  }

  void discardDraftPlan() {
    _draftPlan = null;
    notifyListeners();
  }

  Future<bool> confirmDraftPlan() async {
    final plan = _draftPlan;
    if (plan == null || plan.suggestions.isEmpty) return false;

    final toSave = plan.suggestions.map((s) => s.schedule).toList();
    final ok = await _run((uid) => _repository.addBatch(uid, toSave));
    if (ok) {
      _draftPlan = null;
      notifyListeners();
    }
    return ok;
  }

  // ---------------------------------------------------------------------------
  // Manual Schedule & Rescheduling (FR-05 & FR-06)
  // ---------------------------------------------------------------------------

  Future<bool> addManualSchedule(StudyScheduleModel draft) {
    final conflict = _schedules.any(
          (s) =>
      s.status != ScheduleStatus.cancelled &&
          s.overlapsWith(draft.startTime, draft.endTime),
    );
    if (conflict) {
      _actionError =
      'This time overlaps with an existing study session. Choose another slot.';
      notifyListeners();
      return Future.value(false);
    }

    return _run((uid) => _repository.add(uid, draft));
  }

  Future<bool> setScheduleStatus(String scheduleId, ScheduleStatus status) {
    return _run(
          (uid) => _repository.updateStatus(uid, scheduleId, status),
      tracked: false,
    );
  }

  Future<bool> rescheduleMissedSession(StudyScheduleModel schedule) {
    final slot = _plannerService.findNextAvailableSlot(
      durationMinutes: schedule.durationMinutes,
      existingSchedules:
      _schedules.where((s) => s.id != schedule.id).toList(),
    );
    if (slot == null) {
      _actionError = 'No free study window found in the next 14 days.';
      notifyListeners();
      return Future.value(false);
    }

    return _run(
          (uid) => _repository.updateSlot(
        uid,
        schedule.id,
        startTime: slot.$1,
        endTime: slot.$2,
        durationMinutes: schedule.durationMinutes,
      ),
    );
  }

  Future<bool> deleteSchedule(String scheduleId) {
    return _run((uid) => _repository.delete(uid, scheduleId), tracked: false);
  }

  Future<bool> _run(
      Future<void> Function(String uid) action, {
        bool tracked = true,
      }) async {
    final uid = _uid;
    if (uid == null) {
      _actionError = 'You are not logged in.';
      notifyListeners();
      return false;
    }

    if (tracked) _isSaving = true;
    _actionError = null;
    if (tracked) notifyListeners();
    try {
      await action(uid).timeout(const Duration(seconds: 15));
      return true;
    } on TimeoutException {
      _actionError =
      'Could not reach the server. Check your internet connection and try again.';
      return false;
    } on FirebaseException catch (e) {
      debugPrint('Schedule write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Add studySchedules rule to Firestore security rules.'
          : 'Could not save schedule. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected schedule error: $e');
      _actionError = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }
}