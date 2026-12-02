import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/library_file_model.dart';

class LibraryRepository {
  LibraryRepository({FirebaseFirestore? firestore})
      : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _files =>
      _db.collection('libraryFiles');

  DocumentReference<Map<String, dynamic>> _credits(String uid) =>
      _db.collection('libraryCredits').doc(uid);

  Stream<List<LibraryFileModel>> watchFiles() {
    return _files
        .orderBy('createdAt', descending: true)
        .limit(300)
        .snapshots()
        .map(
          (snap) =>
              snap.docs.map(LibraryFileModel.fromDoc).toList(growable: false),
        );
  }

  Stream<LibraryCredits> watchCredits(String uid) {
    return _credits(uid).snapshots().map((snap) {
      final d = snap.data();
      if (d == null) return const LibraryCredits();
      return LibraryCredits(
        uploads: (d['uploads'] as num?)?.toInt() ?? 0,
        unlocks: (d['unlocks'] as num?)?.toInt() ?? 0,
      );
    });
  }

  Stream<Set<String>> watchUnlocked(String uid) {
    return _db
        .collection('libraryUnlocks')
        .where('uid', isEqualTo: uid)
        .snapshots()
        .map(
          (snap) => snap.docs
              .map((d) => (d.data()['fileId'] ?? '').toString())
              .where((id) => id.isNotEmpty)
              .toSet(),
        );
  }

  /// Chunks go first, then the file record and the +1 credit in one batch.
  /// If the last step fails, the unused chunks stay behind (harmless).
  Future<void> upload({
    required String uid,
    required String uploaderName,
    required String title,
    required String subject,
    required String fileName,
    required String extension,
    required Uint8List bytes,
    void Function(double progress)? onProgress,
  }) async {
    final fileRef = _files.doc();
    final chunks = fileRef.collection('chunks');
    final total = (bytes.length / kLibraryChunkBytes).ceil();
    const perBatch = 6;

    for (var start = 0; start < total; start += perBatch) {
      final batch = _db.batch();
      final end = math.min(start + perBatch, total);
      for (var i = start; i < end; i++) {
        final from = i * kLibraryChunkBytes;
        final to = math.min(from + kLibraryChunkBytes, bytes.length);
        batch.set(chunks.doc('$i'), {
          'index': i,
          'data': base64Encode(bytes.sublist(from, to)),
          'uploaderId': uid,
        });
      }
      await batch.commit();
      onProgress?.call(end / total * 0.95);
    }

    final batch = _db.batch();
    batch.set(fileRef, {
      'title': title,
      'subject': subject,
      'fileName': fileName,
      'extension': extension,
      'sizeBytes': bytes.length,
      'chunkCount': total,
      'uploaderId': uid,
      'uploaderName': uploaderName,
      'downloads': 0,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _credits(uid),
      {
        'uploads': FieldValue.increment(1),
        'unlocks': FieldValue.increment(0),
        'lastUploadId': fileRef.id,
      },
      SetOptions(merge: true),
    );
    await batch.commit();
    onProgress?.call(1);
  }

  /// Spends one credit: unlock record + credit counter + download counter.
  Future<void> unlock({required String uid, required String fileId}) {
    final batch = _db.batch();
    batch.set(_db.collection('libraryUnlocks').doc('${uid}_$fileId'), {
      'uid': uid,
      'fileId': fileId,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.set(
      _credits(uid),
      {
        'unlocks': FieldValue.increment(1),
        'lastUnlockId': fileId,
      },
      SetOptions(merge: true),
    );
    batch.update(_files.doc(fileId), {'downloads': FieldValue.increment(1)});
    return batch.commit();
  }

  Future<Uint8List> loadBytes(LibraryFileModel file) async {
    final snap = await _files
        .doc(file.id)
        .collection('chunks')
        .orderBy('index')
        .get();
    if (snap.docs.length != file.chunkCount) {
      throw StateError('Incomplete file: ${snap.docs.length}/${file.chunkCount}');
    }
    final builder = BytesBuilder(copy: false);
    for (final doc in snap.docs) {
      final b64 = (doc.data()['data'] ?? '').toString();
      if (b64.isNotEmpty) {
        builder.add(base64Decode(b64));
      }
    }
    return builder.takeBytes();
  }

  Future<void> delete(LibraryFileModel file) async {
    final batch = _db.batch();
    for (var i = 0; i < file.chunkCount; i++) {
      batch.delete(_files.doc(file.id).collection('chunks').doc('$i'));
    }
    batch.delete(_files.doc(file.id));
    await batch.commit();
  }
}
