import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'package:flutter/foundation.dart';

import '../models/mistake_model.dart';
import '../models/study_circle_model.dart';
import '../repositories/mistake_repository.dart';

class MistakeProvider extends ChangeNotifier {
  MistakeProvider({MistakeRepository? repository})
      : _repository = repository ?? MistakeRepository();

  final MistakeRepository _repository;

  StreamSubscription<List<MistakeModel>>? _sub;
  String? _uid;

  List<MistakeModel> _mistakes = const [];
  String _searchQuery = '';
  String? _selectedSubjectId;
  MistakeStatus? _statusFilter;
  MistakeReason? _reasonFilter;
  bool _hideSolutions = false;
  bool _isLoading = false;
  bool _isSaving = false;
  String? _error;
  String? _actionError;

  List<MistakeModel> get mistakes => _mistakes;
  String get searchQuery => _searchQuery;
  String? get selectedSubjectId => _selectedSubjectId;
  MistakeStatus? get statusFilter => _statusFilter;
  MistakeReason? get reasonFilter => _reasonFilter;
  bool get hideSolutions => _hideSolutions;
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;
  String? get error => _error;
  String? get actionError => _actionError;

  int get totalCount => _mistakes.length;

  int get needsReviewCount =>
      _mistakes.where((m) => m.status == MistakeStatus.needsReview).length;

  int get practicingCount =>
      _mistakes.where((m) => m.status == MistakeStatus.practicing).length;

  int get masteredCount =>
      _mistakes.where((m) => m.status == MistakeStatus.mastered).length;

  double get masteryProgress =>
      _mistakes.isEmpty ? 0.0 : masteredCount / _mistakes.length;

  MistakeReason? get topReason {
    if (_mistakes.isEmpty) return null;
    final counts = <MistakeReason, int>{};
    for (final m in _mistakes) {
      counts[m.reason] = (counts[m.reason] ?? 0) + 1;
    }
    MistakeReason? best;
    int bestCount = 0;
    counts.forEach((reason, count) {
      if (count > bestCount) {
        best = reason;
        bestCount = count;
      }
    });
    return best;
  }

  String? get weakestSubjectId {
    final counts = <String, int>{};
    for (final m in _mistakes) {
      final sid = m.subjectId;
      if (sid == null || sid.isEmpty) continue;
      if (m.status == MistakeStatus.mastered) continue;
      counts[sid] = (counts[sid] ?? 0) + 1;
    }
    String? bestId;
    int bestCount = 0;
    counts.forEach((sid, count) {
      if (count > bestCount) {
        bestId = sid;
        bestCount = count;
      }
    });
    return bestId;
  }

  List<MistakeModel> get filteredMistakes {
    final q = _searchQuery.trim().toLowerCase();
    return _mistakes.where((m) {
      if (_selectedSubjectId != null && m.subjectId != _selectedSubjectId) {
        return false;
      }
      if (_statusFilter != null && m.status != _statusFilter) {
        return false;
      }
      if (_reasonFilter != null && m.reason != _reasonFilter) {
        return false;
      }
      if (q.isNotEmpty) {
        final inQuestion = m.question.toLowerCase().contains(q);
        final inChapter = m.chapter.toLowerCase().contains(q);
        final inWrong = m.wrongAttempt.toLowerCase().contains(q);
        final inSolution = m.correctSolution.toLowerCase().contains(q);
        final inTakeaway = m.keyTakeaway.toLowerCase().contains(q);
        final inFiles =
            m.attachments.any((a) => a.name.toLowerCase().contains(q));
        if (!inQuestion &&
            !inChapter &&
            !inWrong &&
            !inSolution &&
            !inTakeaway &&
            !inFiles) {
          return false;
        }
      }
      return true;
    }).toList(growable: false);
  }

  void bindUser(String? uid) {
    if (uid == _uid) return;
    _sub?.cancel();
    _sub = null;
    _uid = uid;
    _mistakes = const [];
    _error = null;
    _actionError = null;

    if (uid == null) {
      _isLoading = false;
      return;
    }

    _isLoading = true;
    _sub = _repository.watchMistakes(uid).listen(
      (items) {
        _mistakes = items;
        _isLoading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Mistakes stream failed: $e');
        _isLoading = false;
        _error = 'Could not load your mistake log. Check your connection.';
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

  void setSearchQuery(String value) {
    _searchQuery = value;
    notifyListeners();
  }

  void setSubjectFilter(String? subjectId) {
    _selectedSubjectId = subjectId;
    notifyListeners();
  }

  void setStatusFilter(MistakeStatus? status) {
    _statusFilter = status;
    notifyListeners();
  }

  void setReasonFilter(MistakeReason? reason) {
    _reasonFilter = reason;
    notifyListeners();
  }

  void toggleHideSolutions() {
    _hideSolutions = !_hideSolutions;
    notifyListeners();
  }

  void clearFilters() {
    _searchQuery = '';
    _selectedSubjectId = null;
    _statusFilter = null;
    _reasonFilter = null;
    notifyListeners();
  }

  Future<Uint8List> loadAttachmentBytes({
    required String mistakeId,
    required CircleAttachment attachment,
  }) async {
    final uid = _uid;
    if (uid == null) return Uint8List(0);
    return _repository.loadAttachmentBytes(
      uid: uid,
      mistakeId: mistakeId,
      attachment: attachment,
    );
  }

  Future<List<CircleAttachment>> materializeAttachmentsForShare(
    MistakeModel mistake,
  ) async {
    final uid = _uid;
    if (uid == null || mistake.attachments.isEmpty) return const [];
    final out = <CircleAttachment>[];
    for (final att in mistake.attachments) {
      if (!att.isChunked && att.base64Data.isNotEmpty) {
        out.add(att);
        continue;
      }
      final bytes = await _repository.loadAttachmentBytes(
        uid: uid,
        mistakeId: mistake.id,
        attachment: att,
      );
      if (bytes.isNotEmpty) {
        out.add(
          CircleAttachment(
            name: att.name,
            extension: att.extension,
            sizeBytes: bytes.length,
            base64Data: base64Encode(bytes),
          ),
        );
      }
    }
    return out;
  }

  Future<bool> addMistake({
    required String question,
    String? subjectId,
    String chapter = '',
    MistakeReason reason = MistakeReason.conceptGap,
    MistakeStatus status = MistakeStatus.needsReview,
    String wrongAttempt = '',
    String correctSolution = '',
    String keyTakeaway = '',
    List<String> imageBase64List = const [],
    List<CircleAttachment> attachments = const [],
  }) {
    return _run((uid) {
      return _repository.add(
        uid,
        MistakeModel(
          id: '',
          question: question.trim(),
          subjectId: subjectId,
          chapter: chapter.trim(),
          reason: reason,
          status: status,
          wrongAttempt: wrongAttempt.trim(),
          correctSolution: correctSolution.trim(),
          keyTakeaway: keyTakeaway.trim(),
          imageBase64List: imageBase64List,
          attachments: attachments,
        ),
      );
    });
  }

  Future<bool> updateMistake({
    required MistakeModel existing,
    required String question,
    String? subjectId,
    String chapter = '',
    required MistakeReason reason,
    required MistakeStatus status,
    String wrongAttempt = '',
    String correctSolution = '',
    String keyTakeaway = '',
    List<String> imageBase64List = const [],
    List<CircleAttachment> attachments = const [],
  }) {
    return _run((uid) {
      return _repository.update(
        uid,
        MistakeModel(
          id: existing.id,
          question: question.trim(),
          subjectId: subjectId,
          chapter: chapter.trim(),
          reason: reason,
          status: status,
          wrongAttempt: wrongAttempt.trim(),
          correctSolution: correctSolution.trim(),
          keyTakeaway: keyTakeaway.trim(),
          imageBase64List: imageBase64List,
          attachments: attachments,
          reviewCount: existing.reviewCount,
        ),
      );
    });
  }

  Future<bool> cycleStatus(MistakeModel mistake) {
    return setStatus(mistake, mistake.status.nextStatus);
  }

  Future<bool> setStatus(MistakeModel mistake, MistakeStatus status) {
    return _run((uid) {
      final bumpReview = status != MistakeStatus.needsReview
          ? mistake.reviewCount + 1
          : mistake.reviewCount;
      return _repository.updateStatus(
        uid: uid,
        mistakeId: mistake.id,
        status: status,
        reviewCount: bumpReview,
      );
    });
  }

  Future<bool> deleteMistake(String id) {
    return _run((uid) => _repository.delete(uid, id));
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
      await action(uid).timeout(const Duration(seconds: 25));
      return true;
    } on TimeoutException {
      _actionError = 'Could not reach the server. Check your internet connection.';
      return false;
    } on FirebaseException catch (e) {
      debugPrint('Mistake write failed: ${e.code}');
      _actionError = 'Could not save mistake. Please try again.';
      return false;
    } catch (e) {
      debugPrint('Unexpected mistake error: $e');
      _actionError = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}