import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../models/task_model.dart';
import '../repositories/task_repository.dart';

/// pending = open tasks (not started + in progress).
enum TaskFilter { all, pending, inProgress, overdue, completed }

class TaskProvider extends ChangeNotifier {
  TaskProvider({TaskRepository? repository})
      : _repository = repository ?? TaskRepository();

  final TaskRepository _repository;

  StreamSubscription<List<TaskModel>>? _subscription;
  String? _uid;
  List<TaskModel> _tasks = const [];
  TaskFilter _filter = TaskFilter.pending;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String? _actionError;

  List<TaskModel> get tasks => _tasks;
  TaskFilter get filter => _filter;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  /// Open tasks: not started or in progress.
  int get pendingCount => _tasks.where((t) => t.isPending).length;
  int get inProgressCount => _tasks.where((t) => t.isInProgress).length;
  int get completedCount => _tasks.where((t) => t.isCompleted).length;
  int get overdueCount {
    final now = DateTime.now();
    return _tasks.where((t) => t.isOverdue(now)).length;
  }

  void setFilter(TaskFilter filter) {
    if (filter == _filter) return;
    _filter = filter;
    notifyListeners();
  }

  /// Tasks that match the selected filter, in a sensible order.
  List<TaskModel> get visibleTasks {
    final now = DateTime.now();
    final list = _tasks.where((t) {
      switch (_filter) {
        case TaskFilter.all:
          return true;
        case TaskFilter.pending:
          return t.isPending;
        case TaskFilter.inProgress:
          return t.isInProgress;
        case TaskFilter.overdue:
          return t.isOverdue(now);
        case TaskFilter.completed:
          return t.isCompleted;
      }
    }).toList();
    list.sort(_compare);
    return list;
  }

  /// Open tasks, earliest deadline first (overdue ones come first).
  List<TaskModel> pendingByDeadline({int? limit}) {
    final list = _tasks.where((t) => t.isPending).toList()..sort(_compare);
    return limit == null ? list : list.take(limit).toList();
  }

  static int _compare(TaskModel a, TaskModel b) {
    // In progress first, then not started, then completed, then the rest.
    int rank(TaskModel t) {
      if (t.isInProgress) return 0;
      if (t.isPending) return 1;
      if (t.isCompleted) return 2;
      return 3;
    }

    final byRank = rank(a).compareTo(rank(b));
    if (byRank != 0) return byRank;

    if (a.isCompleted && b.isCompleted) {
      final aDone = a.completedAt ?? a.deadline;
      final bDone = b.completedAt ?? b.deadline;
      return bDone.compareTo(aDone); // latest first
    }

    final byDeadline = a.deadline.compareTo(b.deadline);
    if (byDeadline != 0) return byDeadline;
    return a.priority.index.compareTo(b.priority.index); // high first
  }

  /// Called by the ProxyProvider whenever the logged-in user changes.
  /// It does not notify listeners because it runs during the build phase.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _tasks = const [];
    _error = null;
    _actionError = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _subscription = _repository.watchTasks(uid).listen(
          (tasks) {
        _tasks = tasks;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Tasks stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your tasks. Check your connection.';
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
  // Create, update, status, delete
  // ---------------------------------------------------------------------------

  Future<bool> addTask(TaskModel draft) {
    return _run((uid) => _repository.add(uid, draft));
  }

  Future<bool> updateTask(TaskModel task) {
    return _run((uid) => _repository.update(uid, task));
  }

  /// Moves a task between pending, in progress and completed.
  Future<bool> setStatus(String taskId, TaskStatus status) {
    return _run((uid) => _repository.setStatus(uid, taskId, status));
  }

  Future<bool> setCompleted(String taskId, bool completed) {
    return setStatus(
      taskId,
      completed ? TaskStatus.completed : TaskStatus.pending,
    );
  }

  Future<bool> deleteTask(String taskId) {
    return _run((uid) => _repository.delete(uid, taskId));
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
      debugPrint('Task write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Check that the Firestore security rules are published.'
          : 'Could not save. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected task error: $e');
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