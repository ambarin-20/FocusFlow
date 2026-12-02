import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../models/exam_model.dart';
import '../repositories/exam_repository.dart';

enum ExamFilter { upcoming, past, all }

class ExamProvider extends ChangeNotifier {
  ExamProvider({ExamRepository? repository})
      : _repository = repository ?? ExamRepository();

  static const int maxChecklistItems = 50;

  final ExamRepository _repository;

  StreamSubscription<List<ExamModel>>? _subscription;
  String? _uid;
  List<ExamModel> _exams = const [];
  ExamFilter _filter = ExamFilter.upcoming;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String? _actionError;

  List<ExamModel> get exams => _exams;
  ExamFilter get filter => _filter;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  int get upcomingCount {
    final now = DateTime.now();
    return _exams.where((e) => !e.isPast(now)).length;
  }

  int get pastCount {
    final now = DateTime.now();
    return _exams.where((e) => e.isPast(now)).length;
  }

  ExamModel? examById(String id) {
    for (final exam in _exams) {
      if (exam.id == id) return exam;
    }
    return null;
  }

  void setFilter(ExamFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    notifyListeners();
  }

  /// Exams that match the selected filter. Upcoming come first (nearest
  /// first), past ones after them (most recent first).
  List<ExamModel> get visibleExams {
    final now = DateTime.now();
    final list = _exams.where((e) {
      switch (_filter) {
        case ExamFilter.upcoming:
          return !e.isPast(now);
        case ExamFilter.past:
          return e.isPast(now);
        case ExamFilter.all:
          return true;
      }
    }).toList();
    list.sort((a, b) => _compare(a, b, now));
    return list;
  }

  /// Upcoming exams, nearest first.
  List<ExamModel> upcomingExams({int? limit}) {
    final now = DateTime.now();
    final list = _exams.where((e) => !e.isPast(now)).toList()
      ..sort((a, b) => a.examDate.compareTo(b.examDate));
    return limit == null ? list : list.take(limit).toList();
  }

  static int _compare(ExamModel a, ExamModel b, DateTime now) {
    final aPast = a.isPast(now);
    final bPast = b.isPast(now);
    if (aPast != bPast) return aPast ? 1 : -1;
    return aPast
        ? b.examDate.compareTo(a.examDate)
        : a.examDate.compareTo(b.examDate);
  }

  /// Called by the ProxyProvider whenever the logged-in user changes.
  /// It does not notify listeners because it runs during the build phase.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _exams = const [];
    _error = null;
    _actionError = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _subscription = _repository.watchExams(uid).listen(
          (exams) {
        _exams = exams;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Exams stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your exams. Check your connection.';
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

  // ---------------------------------------------------------------------------
  // Exams
  // ---------------------------------------------------------------------------

  Future<bool> addExam(ExamModel draft) {
    return _run((uid) => _repository.add(uid, draft));
  }

  Future<bool> updateExam(ExamModel exam) {
    return _run((uid) => _repository.update(uid, exam));
  }

  Future<bool> deleteExam(String examId) {
    return _run((uid) => _repository.delete(uid, examId));
  }

  // ---------------------------------------------------------------------------
  // Checklist
  // ---------------------------------------------------------------------------

  Future<bool> addChecklistItem(String examId, String text) {
    return _saveChecklist(examId, (items) {
      if (items.length >= maxChecklistItems) return null;
      return [
        ...items,
        ChecklistItem(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          text: text.trim(),
        ),
      ];
    }, limitMessage: 'A checklist can have up to $maxChecklistItems items.');
  }

  Future<bool> toggleChecklistItem(String examId, String itemId) {
    return _saveChecklist(examId, (items) {
      return [
        for (final item in items)
          item.id == itemId ? item.copyWith(done: !item.done) : item,
      ];
    });
  }

  Future<bool> removeChecklistItem(String examId, String itemId) {
    return _saveChecklist(examId, (items) {
      return items.where((item) => item.id != itemId).toList();
    });
  }

  Future<bool> _saveChecklist(
      String examId,
      List<ChecklistItem>? Function(List<ChecklistItem> items) change, {
        String? limitMessage,
      }) {
    final exam = examById(examId);
    if (exam == null) {
      _actionError = 'This exam no longer exists.';
      notifyListeners();
      return Future.value(false);
    }

    final updated = change(exam.checklist);
    if (updated == null) {
      _actionError = limitMessage ?? 'Could not update the checklist.';
      notifyListeners();
      return Future.value(false);
    }

    // Not tracked as "saving": ticking an item should never disable the UI.
    return _run(
          (uid) => _repository.updateChecklist(uid, examId, updated),
      tracked: false,
    );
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
      debugPrint('Exam write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Check that the Firestore security rules are published.'
          : 'Could not save. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected exam error: $e');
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