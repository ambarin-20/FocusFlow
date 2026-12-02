import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class NotePalette {
  const NotePalette(this.name, this.colorValue);

  final String name;
  final int colorValue;

  Color get color => Color(colorValue);

  static const List<NotePalette> options = [
    NotePalette('Ocean Cyan', 0xFF00B4D8),
    NotePalette('Royal Indigo', 0xFF6366F1),
    NotePalette('Emerald Mint', 0xFF10B981),
    NotePalette('Amber Sunset', 0xFFF59E0B),
    NotePalette('Rose Berry', 0xFFEC4899),
  ];
}

class NoteModel {
  const NoteModel({
    required this.id,
    required this.title,
    required this.content,
    this.subjectId,
    this.tags = const [],
    this.isPinned = false,
    this.cardColor = 0xFF00B4D8,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String content;
  final String? subjectId;
  final List<String> tags;
  final bool isPinned;
  final int cardColor;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Color get backgroundColor => Color(cardColor);

  DateTime get sortDate =>
      updatedAt ?? createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  int get wordCount {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 0;
    return trimmed.split(RegExp(r'\s+')).length;
  }

  String get readingTimeLabel {
    final mins = (wordCount / 200).ceil();
    return mins <= 1 ? '1 min read' : '$mins min read';
  }

  NoteModel copyWith({
    String? id,
    String? title,
    String? content,
    String? subjectId,
    bool clearSubject = false,
    List<String>? tags,
    bool? isPinned,
    int? cardColor,
  }) {
    return NoteModel(
      id: id ?? this.id,
      title: title ?? this.title,
      content: content ?? this.content,
      subjectId: clearSubject ? null : (subjectId ?? this.subjectId),
      tags: tags ?? this.tags,
      isPinned: isPinned ?? this.isPinned,
      cardColor: cardColor ?? this.cardColor,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory NoteModel.fromMap(String id, Map<String, dynamic> map) {
    return NoteModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      content: (map['content'] as String?) ?? '',
      subjectId: map['subjectId'] as String?,
      tags: (map['tags'] as List?)?.whereType<String>().toList() ?? const [],
      isPinned: (map['isPinned'] as bool?) ?? false,
      cardColor: (map['cardColor'] as num?)?.toInt() ?? 0xFF00B4D8,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'content': content,
      'subjectId': subjectId,
      'tags': tags,
      'isPinned': isPinned,
      'cardColor': cardColor,
    };
  }
}