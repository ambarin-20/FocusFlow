import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

/// Biggest file the library accepts. Files are stored in Firestore chunks.
const int kLibraryMaxBytes = 30 * 1024 * 1024;

/// Size of one stored chunk (base64 of this stays under the 1 MiB doc limit).
const int kLibraryChunkBytes = 550 * 1024;

const List<String> kLibraryExtensions = <String>[
  'pdf',
  'ppt',
  'pptx',
  'doc',
  'docx',
];

int _asInt(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? 0}') ?? 0;

class LibraryFileModel {
  const LibraryFileModel({
    required this.id,
    required this.title,
    required this.subject,
    required this.fileName,
    required this.extension,
    required this.sizeBytes,
    required this.chunkCount,
    required this.uploaderId,
    required this.uploaderName,
    required this.downloads,
    required this.createdAt,
  });

  final String id;
  final String title;
  final String subject;
  final String fileName;
  final String extension;
  final int sizeBytes;
  final int chunkCount;
  final String uploaderId;
  final String uploaderName;
  final int downloads;
  final DateTime createdAt;

  factory LibraryFileModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final ts = d['createdAt'];
    return LibraryFileModel(
      id: doc.id,
      title: (d['title'] ?? '').toString(),
      subject: (d['subject'] ?? '').toString(),
      fileName: (d['fileName'] ?? 'file').toString(),
      extension: (d['extension'] ?? '').toString().toLowerCase(),
      sizeBytes: _asInt(d['sizeBytes']),
      chunkCount: _asInt(d['chunkCount']),
      uploaderId: (d['uploaderId'] ?? '').toString(),
      uploaderName: (d['uploaderName'] ?? 'Student').toString(),
      downloads: _asInt(d['downloads']),
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
    );
  }

  /// 'PDF', 'Slides' or 'Document'.
  String get kind {
    switch (extension) {
      case 'pdf':
        return 'PDF';
      case 'ppt':
      case 'pptx':
        return 'Slides';
      default:
        return 'Document';
    }
  }

  String get formattedSize {
    if (sizeBytes < 1024) return '$sizeBytes B';
    final kb = sizeBytes / 1024;
    if (kb < 1024) return '${kb.toStringAsFixed(0)} KB';
    return '${(kb / 1024).toStringAsFixed(1)} MB';
  }
}

/// uploads = files I shared, unlocks = files I downloaded with a credit.
class LibraryCredits {
  const LibraryCredits({this.uploads = 0, this.unlocks = 0});

  final int uploads;
  final int unlocks;

  int get available => math.max(0, uploads - unlocks);
}
