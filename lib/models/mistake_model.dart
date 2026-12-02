import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'study_circle_model.dart';

enum MistakeReason {
  conceptGap,
  sillyMistake,
  formulaMemory,
  timePressure;

  String get key => name;

  String get label => switch (this) {
        MistakeReason.conceptGap => 'Concept Gap',
        MistakeReason.sillyMistake => 'Silly Mistake',
        MistakeReason.formulaMemory => 'Formula / Memory',
        MistakeReason.timePressure => 'Time Pressure',
      };

  Color get color => switch (this) {
        MistakeReason.conceptGap => const Color(0xFF7C3AED),
        MistakeReason.sillyMistake => const Color(0xFFD97706),
        MistakeReason.formulaMemory => const Color(0xFF0284C7),
        MistakeReason.timePressure => const Color(0xFFDC2626),
      };

  Color get bgColor => switch (this) {
        MistakeReason.conceptGap => const Color(0xFFF3E8FF),
        MistakeReason.sillyMistake => const Color(0xFFFEF3C7),
        MistakeReason.formulaMemory => const Color(0xFFE0F2FE),
        MistakeReason.timePressure => const Color(0xFFFEE2E2),
      };

  IconData get icon => switch (this) {
        MistakeReason.conceptGap => Icons.lightbulb_outline_rounded,
        MistakeReason.sillyMistake => Icons.error_outline_rounded,
        MistakeReason.formulaMemory => Icons.functions_rounded,
        MistakeReason.timePressure => Icons.timer_outlined,
      };

  static MistakeReason fromKey(String? raw) {
    for (final v in MistakeReason.values) {
      if (v.name == raw) return v;
    }
    return MistakeReason.conceptGap;
  }
}

enum MistakeStatus {
  needsReview,
  practicing,
  mastered;

  String get key => name;

  String get label => switch (this) {
        MistakeStatus.needsReview => 'Needs Review',
        MistakeStatus.practicing => 'Practicing',
        MistakeStatus.mastered => 'Mastered',
      };

  Color get color => switch (this) {
        MistakeStatus.needsReview => const Color(0xFFDC2626),
        MistakeStatus.practicing => const Color(0xFFD97706),
        MistakeStatus.mastered => const Color(0xFF15803D),
      };

  Color get bgColor => switch (this) {
        MistakeStatus.needsReview => const Color(0xFFFEE2E2),
        MistakeStatus.practicing => const Color(0xFFFEF3C7),
        MistakeStatus.mastered => const Color(0xFFDCFCE7),
      };

  IconData get icon => switch (this) {
        MistakeStatus.needsReview => Icons.flag_rounded,
        MistakeStatus.practicing => Icons.autorenew_rounded,
        MistakeStatus.mastered => Icons.verified_rounded,
      };

  MistakeStatus get nextStatus => switch (this) {
        MistakeStatus.needsReview => MistakeStatus.practicing,
        MistakeStatus.practicing => MistakeStatus.mastered,
        MistakeStatus.mastered => MistakeStatus.needsReview,
      };

  static MistakeStatus fromKey(String? raw) {
    for (final v in MistakeStatus.values) {
      if (v.name == raw) return v;
    }
    return MistakeStatus.needsReview;
  }
}

Map<String, dynamic> _asMap(Object? raw) {
  if (raw is Map<String, dynamic>) return raw;
  if (raw is Map) {
    return raw.map((k, v) => MapEntry(k.toString(), v));
  }
  return const {};
}

class MistakeModel {
  const MistakeModel({
    required this.id,
    required this.question,
    this.subjectId,
    this.chapter = '',
    this.reason = MistakeReason.conceptGap,
    this.status = MistakeStatus.needsReview,
    this.wrongAttempt = '',
    this.correctSolution = '',
    this.keyTakeaway = '',
    this.imageBase64List = const [],
    this.attachments = const [],
    this.reviewCount = 0,
    this.createdAt,
    this.updatedAt,
    this.lastReviewedAt,
  });

  final String id;
  final String question;
  final String? subjectId;
  final String chapter;
  final MistakeReason reason;
  final MistakeStatus status;
  final String wrongAttempt;
  final String correctSolution;
  final String keyTakeaway;
  final List<String> imageBase64List;
  final List<CircleAttachment> attachments;
  final int reviewCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? lastReviewedAt;

  String get imageBase64 =>
      imageBase64List.isNotEmpty ? imageBase64List.first : '';

  bool get hasImage => imageBase64List.isNotEmpty;

  bool get hasAttachments => attachments.isNotEmpty;

  factory MistakeModel.fromMap(String id, Map<String, dynamic> map) {
    final rawImages = map['imageBase64List'];
    final parsedImages = <String>[
      if (rawImages is Iterable)
        ...rawImages
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty),
    ];
    final legacyImg = (map['imageBase64'] ?? '').toString().trim();
    if (parsedImages.isEmpty && legacyImg.isNotEmpty) {
      parsedImages.add(legacyImg);
    }

    final rawAtts = map['attachments'];
    final parsedAtts = <CircleAttachment>[
      if (rawAtts is Iterable)
        ...rawAtts.map((e) => CircleAttachment.fromMap(_asMap(e))),
    ];

    return MistakeModel(
      id: id,
      question: (map['question'] as String?) ?? '',
      subjectId: map['subjectId'] as String?,
      chapter: (map['chapter'] as String?) ?? '',
      reason: MistakeReason.fromKey(map['reason'] as String?),
      status: MistakeStatus.fromKey(map['status'] as String?),
      wrongAttempt: (map['wrongAttempt'] as String?) ?? '',
      correctSolution: (map['correctSolution'] as String?) ?? '',
      keyTakeaway: (map['keyTakeaway'] as String?) ?? '',
      imageBase64List: parsedImages,
      attachments: parsedAtts,
      reviewCount: (map['reviewCount'] as num?)?.toInt() ?? 0,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
      lastReviewedAt: (map['lastReviewedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'question': question,
      'subjectId': subjectId,
      'chapter': chapter,
      'reason': reason.key,
      'status': status.key,
      'wrongAttempt': wrongAttempt,
      'correctSolution': correctSolution,
      'keyTakeaway': keyTakeaway,
      'imageBase64': imageBase64,
      'imageBase64List': imageBase64List,
      'attachments': attachments.map((a) => a.toMap()).toList(growable: false),
      'reviewCount': reviewCount,
    };
  }
}