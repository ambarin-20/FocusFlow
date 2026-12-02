import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../models/reminder_model.dart';
import '../repositories/reminder_repository.dart';

class ReminderProvider extends ChangeNotifier {
  ReminderProvider({ReminderRepository? repository})
      : _repository = repository ?? ReminderRepository();

  final ReminderRepository _repository;

  StreamSubscription<List<ReminderModel>>? _subscription;
  String? _uid;
  List<ReminderModel> _reminders = const [];
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String? _actionError;

  List<ReminderModel> get reminders => _reminders;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  /// Called by the ProxyProvider whenever the logged-in user changes.
  /// It does not notify listeners because it runs during the build phase.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _reminders = const [];
    _error = null;
    _actionError = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _subscription = _repository.watch(uid).listen(
          (list) {
        _reminders = [...list]
          ..sort((a, b) => a.remindAt.compareTo(b.remindAt));
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Reminders stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your reminders. Check your connection.';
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

  Future<bool> add(ReminderModel draft) {
    return _run((uid) => _repository.add(uid, draft));
  }

  Future<bool> update(ReminderModel reminder) {
    return _run((uid) => _repository.update(uid, reminder));
  }

  Future<bool> delete(String id) {
    return _run((uid) => _repository.delete(uid, id));
  }

  /// A reminder that repeats moves to its next time. A single one is marked
  /// as done.
  Future<bool> complete(ReminderModel reminder) {
    if (reminder.repeat != ReminderRepeat.none) {
      final next = reminder.nextOccurrence();
      return _run(
            (uid) => _repository.reschedule(uid, reminder.id, next),
        tracked: false,
      );
    }
    return _run(
          (uid) => _repository.setDone(uid, reminder.id, true),
      tracked: false,
    );
  }

  Future<bool> reopen(ReminderModel reminder) {
    return _run(
          (uid) => _repository.setDone(uid, reminder.id, false),
      tracked: false,
    );
  }

  /// Moves a single (non-repeating) reminder to one hour from now.
  Future<bool> snooze(ReminderModel reminder) {
    final next = DateTime.now().add(const Duration(hours: 1));
    return _run(
          (uid) => _repository.reschedule(uid, reminder.id, next),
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
      debugPrint('Reminder write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Check that the Firestore security rules are published.'
          : 'Could not save. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected reminder error: $e');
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