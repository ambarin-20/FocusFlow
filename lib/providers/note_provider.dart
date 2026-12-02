import 'dart:async';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../models/note_model.dart';
import '../repositories/note_repository.dart';

class NoteProvider extends ChangeNotifier {
  NoteProvider({NoteRepository? repository})
      : _repository = repository ?? NoteRepository();

  static const String filterAll = 'all';
  static const String filterPinned = 'pinned';

  final NoteRepository _repository;

  StreamSubscription<List<NoteModel>>? _subscription;
  String? _uid;
  List<NoteModel> _notes = const [];
  String _searchQuery = '';
  String _selectedFilter = filterAll;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String? _actionError;

  List<NoteModel> get notes => _notes;
  String get searchQuery => _searchQuery;
  String get selectedFilter => _selectedFilter;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  int get pinnedCount => _notes.where((n) => n.isPinned).length;
  int get totalWords => _notes.fold<int>(0, (sum, n) => sum + n.wordCount);

  void setSearchQuery(String query) {
    if (query == _searchQuery) return;
    _searchQuery = query;
    notifyListeners();
  }

  void setFilter(String filter) {
    if (filter == _selectedFilter) return;
    _selectedFilter = filter;
    notifyListeners();
  }

  List<NoteModel> get visibleNotes {
    final q = _searchQuery.trim().toLowerCase();
    final filtered = _notes.where((note) {
      if (_selectedFilter == filterPinned && !note.isPinned) {
        return false;
      } else if (_selectedFilter != filterAll &&
          _selectedFilter != filterPinned &&
          note.subjectId != _selectedFilter) {
        return false;
      }

      if (q.isEmpty) return true;
      final inTitle = note.title.toLowerCase().contains(q);
      final inContent = note.content.toLowerCase().contains(q);
      final inTags = note.tags.any((t) => t.toLowerCase().contains(q));
      return inTitle || inContent || inTags;
    }).toList();

    filtered.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      return b.sortDate.compareTo(a.sortDate);
    });
    return filtered;
  }

  void bindUser(String? uid) {
    if (uid == _uid) return;
    _subscription?.cancel();
    _subscription = null;
    _uid = uid;
    _notes = const [];
    _error = null;
    _actionError = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _subscription = _repository.watchNotes(uid).listen(
      (items) {
        _notes = items;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Notes stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your notes. Check your connection.';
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

  Future<bool> addNote(NoteModel draft) async {
    final created = await createNote(draft);
    return created != null;
  }

  Future<NoteModel?> createNote(NoteModel draft) async {
    final uid = _uid;
    if (uid == null) {
      _actionError = 'You are not logged in.';
      notifyListeners();
      return null;
    }

    _isSaving = true;
    _actionError = null;
    notifyListeners();
    try {
      final created = await _repository
          .add(uid, draft)
          .timeout(const Duration(seconds: 15));
      return created;
    } on TimeoutException {
      _actionError =
          'Could not reach the server. Check your internet connection and try again.';
      return null;
    } on FirebaseException catch (e) {
      debugPrint('Note write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Check that Firestore rules allow notes.'
          : 'Could not save note. Please try again.';
      return null;
    } catch (e) {
      debugPrint('Unexpected note error: $e');
      _actionError = 'Something went wrong. Please try again.';
      return null;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateNote(NoteModel note) {
    return _run((uid) => _repository.update(uid, note));
  }

  Future<bool> togglePin(NoteModel note) {
    return _run(
      (uid) => _repository.setPinned(uid, note.id, !note.isPinned),
      tracked: false,
    );
  }

  Future<bool> deleteNote(String noteId) {
    return _run((uid) => _repository.delete(uid, noteId));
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
      debugPrint('Note write failed: ${e.code}');
      _actionError = e.code == 'permission-denied'
          ? 'Permission denied. Check that Firestore rules allow notes.'
          : 'Could not save note. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected note error: $e');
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
