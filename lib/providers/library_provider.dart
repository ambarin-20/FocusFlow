import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/library_file_model.dart';
import '../repositories/library_repository.dart';

class LibraryException implements Exception {
  const LibraryException(this.message);

  final String message;

  @override
  String toString() => message;
}

class LibraryProvider extends ChangeNotifier {
  LibraryProvider({LibraryRepository? repository})
      : _repository = repository ?? LibraryRepository();

  final LibraryRepository _repository;

  String? _uid;
  StreamSubscription<List<LibraryFileModel>>? _filesSub;
  StreamSubscription<LibraryCredits>? _creditsSub;
  StreamSubscription<Set<String>>? _unlockSub;

  List<LibraryFileModel> _files = const [];
  LibraryCredits _credits = const LibraryCredits();
  Set<String> _unlocked = const <String>{};
  bool _loading = true;
  String? _error;
  String _query = '';
  String _typeFilter = 'all';
  bool _uploading = false;
  double _uploadProgress = 0;
  final Set<String> _busyIds = <String>{};

  bool get loading => _loading;
  String? get error => _error;
  LibraryCredits get credits => _credits;
  int get totalCount => _files.length;
  String get typeFilter => _typeFilter;
  bool get uploading => _uploading;
  double get uploadProgress => _uploadProgress;

  bool isMine(LibraryFileModel f) => f.uploaderId == _uid;

  /// Own files and files already unlocked can be downloaded again for free.
  bool isFree(LibraryFileModel f) => isMine(f) || _unlocked.contains(f.id);

  bool isBusy(String fileId) => _busyIds.contains(fileId);

  List<LibraryFileModel> get visibleFiles {
    final q = _query.trim().toLowerCase();
    return _files.where((f) {
      if (_typeFilter != 'all' && f.kind.toLowerCase() != _typeFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return f.title.toLowerCase().contains(q) ||
          f.subject.toLowerCase().contains(q) ||
          f.uploaderName.toLowerCase().contains(q) ||
          f.fileName.toLowerCase().contains(q);
    }).toList(growable: false);
  }

  void setQuery(String value) {
    _query = value;
    notifyListeners();
  }

  void setTypeFilter(String value) {
    _typeFilter = value;
    notifyListeners();
  }

  /// Called by the ProxyProvider. It does not notify during build.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _cancel();
    _uid = uid;
    _files = const [];
    _credits = const LibraryCredits();
    _unlocked = const <String>{};
    _error = null;
    _query = '';
    _typeFilter = 'all';
    _busyIds.clear();
    _uploading = false;
    _uploadProgress = 0;
    _loading = uid != null;
    if (uid == null) return;

    _filesSub = _repository.watchFiles().listen(
      (items) {
        _files = items;
        _loading = false;
        _error = null;
        notifyListeners();
      },
      onError: (Object e) {
        debugPrint('Library load failed: $e');
        _loading = false;
        _error = 'Could not load the library. Check your connection and Firestore rules.';
        notifyListeners();
      },
    );
    _creditsSub = _repository.watchCredits(uid).listen(
      (value) {
        _credits = value;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Library credits failed: $e'),
    );
    _unlockSub = _repository.watchUnlocked(uid).listen(
      (ids) {
        _unlocked = ids;
        notifyListeners();
      },
      onError: (Object e) => debugPrint('Library unlocks failed: $e'),
    );
  }

  Future<void> upload({
    required String uploaderName,
    required String title,
    required String subject,
    required String fileName,
    required String extension,
    required Uint8List bytes,
  }) async {
    final uid = _uid;
    if (uid == null) throw const LibraryException('Please sign in again.');
    final ext = extension.toLowerCase();
    final cleanTitle = title.trim();
    if (!kLibraryExtensions.contains(ext)) {
      throw const LibraryException(
        'Only PDF, PPT, PPTX, DOC and DOCX files are allowed.',
      );
    }
    if (bytes.isEmpty) throw const LibraryException('This file is empty.');
    if (bytes.length > kLibraryMaxBytes) {
      throw const LibraryException('File is larger than 30 MB.');
    }
    if (cleanTitle.isEmpty) {
      throw const LibraryException('Please add a title.');
    }
    if (cleanTitle.length > 120) {
      throw const LibraryException('Title is too long (max 120 characters).');
    }
    if (_uploading) return;

    _uploading = true;
    _uploadProgress = 0;
    notifyListeners();
    try {
      await _repository.upload(
        uid: uid,
        uploaderName: uploaderName.trim().isEmpty ? 'Student' : uploaderName.trim(),
        title: cleanTitle,
        subject: subject.trim(),
        fileName: fileName,
        extension: ext,
        bytes: bytes,
        onProgress: (p) {
          _uploadProgress = p;
          notifyListeners();
        },
      );
    } on FirebaseException catch (e) {
      debugPrint('Library upload failed: ${e.code} ${e.message}');
      throw LibraryException(
        e.code == 'permission-denied'
            ? 'Upload was blocked by Firestore rules. Publish the Library rules first.'
            : 'Upload failed. Check your connection and try again.',
      );
    } finally {
      _uploading = false;
      notifyListeners();
    }
  }

  /// Returns the file bytes. Spends one credit first when needed.
  Future<Uint8List> prepareDownload(LibraryFileModel file) async {
    final uid = _uid;
    if (uid == null) throw const LibraryException('Please sign in again.');
    if (_busyIds.contains(file.id)) {
      throw const LibraryException('This file is already being prepared.');
    }
    _busyIds.add(file.id);
    notifyListeners();
    try {
      if (!isFree(file)) {
        if (_credits.available <= 0) {
          throw const LibraryException(
            'Upload one file first to unlock a download.',
          );
        }
        await _repository.unlock(uid: uid, fileId: file.id);
      }
      return await _repository.loadBytes(file);
    } on LibraryException {
      rethrow;
    } on FirebaseException catch (e) {
      debugPrint('Library download failed: ${e.code} ${e.message}');
      throw LibraryException(
        e.code == 'permission-denied'
            ? 'Not allowed. Upload a file to earn a download credit.'
            : 'Download failed. Check your connection and try again.',
      );
    } catch (e) {
      debugPrint('Library download failed: $e');
      throw const LibraryException(
        'Download failed. Check your connection and try again.',
      );
    } finally {
      _busyIds.remove(file.id);
      notifyListeners();
    }
  }

  Future<void> deleteFile(LibraryFileModel file) async {
    if (!isMine(file)) {
      throw const LibraryException('You can delete only your own uploads.');
    }
    try {
      await _repository.delete(file);
    } catch (e) {
      debugPrint('Library delete failed: $e');
      throw const LibraryException('Could not delete the file.');
    }
  }

  void _cancel() {
    _filesSub?.cancel();
    _creditsSub?.cancel();
    _unlockSub?.cancel();
    _filesSub = null;
    _creditsSub = null;
    _unlockSub = null;
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }
}
