import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;

import '../core/utils/time_utils.dart';
import '../models/study_session_model.dart';
import '../models/subject_model.dart';
import '../repositories/study_repository.dart';
import '../repositories/subject_repository.dart';

class SubjectProvider extends ChangeNotifier {
  SubjectProvider({
    SubjectRepository? subjectRepository,
    StudyRepository? studyRepository,
  })  : _subjectRepository = subjectRepository ?? SubjectRepository(),
        _studyRepository = studyRepository ?? StudyRepository();

  final SubjectRepository _subjectRepository;
  final StudyRepository _studyRepository;

  StreamSubscription<List<SubjectModel>>? _subjectSub;
  StreamSubscription<List<StudySessionModel>>? _sessionSub;
  String? _uid;

  List<SubjectModel> _subjects = const [];
  Map<String, int> _minutesBySubject = const {};
  Map<String, int> _weekMinutesBySubject = const {};
  bool _isLoading = false;
  bool _isSaving = false;
  bool _studyFailed = false;
  String? _error;
  String? _actionError;

  List<SubjectModel> get subjects => _subjects;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  /// False when the study sessions could not be loaded (totals are unknown).
  bool get studyTimeAvailable => !_studyFailed;

  double get totalCredits => _subjects.fold(0.0, (sum, s) => sum + s.credit);

  /// Completed focus minutes for a subject, all time.
  int studiedMinutes(String subjectId) => _minutesBySubject[subjectId] ?? 0;

  /// Completed focus minutes for a subject since Monday of this week.
  int weekMinutes(String subjectId) => _weekMinutesBySubject[subjectId] ?? 0;

  /// This week's focus minutes across all current subjects.
  int get totalWeekMinutes => _subjects.fold<int>(
    0,
        (sum, s) => sum + weekMinutes(s.id),
  );

  bool nameExists(String name, {String? exceptId}) {
    final wanted = name.trim().toLowerCase();
    return _subjects.any(
          (s) => s.id != exceptId && s.name.trim().toLowerCase() == wanted,
    );
  }

  /// Called by the ProxyProvider whenever the logged-in user changes.
  /// It does not notify listeners because it runs during the build phase.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _subjectSub?.cancel();
    _sessionSub?.cancel();
    _subjectSub = null;
    _sessionSub = null;
    _uid = uid;
    _subjects = const [];
    _minutesBySubject = const {};
    _weekMinutesBySubject = const {};
    _error = null;
    _actionError = null;
    _studyFailed = false;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _subjectSub = _subjectRepository.watchSubjects(uid).listen(
          (subjects) {
        _subjects = subjects;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Subjects stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your subjects. Check your connection.';
        notifyListeners();
      },
    );
    _sessionSub = _studyRepository.watchAllSessions(uid).listen(
          (sessions) {
        _minutesBySubject = _sumBySubject(sessions);
        _weekMinutesBySubject = _sumBySubject(sessions, since: _weekStart());
        _studyFailed = false;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Study sessions stream failed: $e');
        _studyFailed = true;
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

  /// Monday 00:00 of the current week.
  DateTime _weekStart() {
    final today = startOfDay(DateTime.now());
    return addDays(today, -(today.weekday - 1));
  }

  Map<String, int> _sumBySubject(
      List<StudySessionModel> sessions, {
        DateTime? since,
      }) {
    final totals = <String, int>{};
    for (final s in sessions) {
      final subjectId = s.subjectId;
      if (subjectId == null || !s.isCompletedFocus) continue;
      if (since != null && s.startTime.isBefore(since)) continue;
      totals[subjectId] = (totals[subjectId] ?? 0) + s.durationMinutes;
    }
    return totals;
  }

  // ---------------------------------------------------------------------------
  // Create, update, delete
  // ---------------------------------------------------------------------------

  Future<bool> addSubject({
    required String name,
    required String courseCode,
    required String teacher,
    required double credit,
    required Color color,
    required double targetHours,
    required double weeklyTargetHours,
  }) {
    return _run((uid) {
      return _subjectRepository.add(
        uid,
        SubjectModel(
          id: '',
          name: name.trim(),
          courseCode: courseCode.trim(),
          teacher: teacher.trim(),
          credit: credit,
          color: color.toARGB32(),
          targetHours: targetHours,
          weeklyTargetHours: weeklyTargetHours,
        ),
      );
    });
  }

  Future<bool> updateSubject({
    required String id,
    required String name,
    required String courseCode,
    required String teacher,
    required double credit,
    required Color color,
    required double targetHours,
    required double weeklyTargetHours,
  }) {
    return _run((uid) {
      return _subjectRepository.update(
        uid,
        SubjectModel(
          id: id,
          name: name.trim(),
          courseCode: courseCode.trim(),
          teacher: teacher.trim(),
          credit: credit,
          color: color.toARGB32(),
          targetHours: targetHours,
          weeklyTargetHours: weeklyTargetHours,
        ),
      );
    });
  }

  Future<bool> deleteSubject(String id) {
    return _run((uid) => _subjectRepository.delete(uid, id));
  }

  Future<bool> _run(Future<void> Function(String uid) action) async {
    final uid = _uid;
    if (uid == null) {
      _actionError = 'You are not logged in.';
      notifyListeners();
      return false;
    }

    _isSaving = true;
    _actionError = null;
    notifyListeners();
    try {
      await action(uid).timeout(const Duration(seconds: 15));
      return true;
    } on TimeoutException {
      _actionError =
      'Could not reach the server. Check your internet connection and try again.';
      return false;
    } on FirebaseException catch (e) {
      debugPrint('Subject write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Check that the Firestore security rules are published.'
          : 'Could not save. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected subject error: $e');
      _actionError = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _subjectSub?.cancel();
    _sessionSub?.cancel();
    super.dispose();
  }
}