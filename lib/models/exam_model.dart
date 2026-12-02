import 'package:cloud_firestore/cloud_firestore.dart';

/// One step of an exam's preparation checklist.
class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.text,
    this.done = false,
  });

  final String id;
  final String text;
  final bool done;

  ChecklistItem copyWith({String? text, bool? done}) => ChecklistItem(
    id: id,
    text: text ?? this.text,
    done: done ?? this.done,
  );

  factory ChecklistItem.fromMap(Map<String, dynamic> map) => ChecklistItem(
    id: (map['id'] as String?) ?? '',
    text: (map['text'] as String?) ?? '',
    done: (map['done'] as bool?) ?? false,
  );

  Map<String, dynamic> toMap() => {'id': id, 'text': text, 'done': done};
}

enum PreparationStatus {
  notStarted('not_started'),
  inProgress('in_progress'),
  ready('ready');

  const PreparationStatus(this.key);

  final String key;
}

class ExamModel {
  const ExamModel({
    required this.id,
    required this.title,
    required this.examDate,
    this.subjectId,
    this.location = '',
    this.topics = const [],
    this.checklist = const [],
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String? subjectId;
  final DateTime examDate;
  final String location;

  /// Important topics for this exam.
  final List<String> topics;

  /// Preparation steps. Progress is calculated from these.
  final List<ChecklistItem> checklist;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int get checklistTotal => checklist.length;
  int get checklistDone => checklist.where((i) => i.done).length;

  /// 0.0 to 1.0. An empty checklist counts as 0.
  double get progress =>
      checklistTotal == 0 ? 0 : checklistDone / checklistTotal;

  PreparationStatus get preparationStatus => statusFor(checklist);

  static PreparationStatus statusFor(List<ChecklistItem> items) {
    final done = items.where((i) => i.done).length;
    if (done == 0) return PreparationStatus.notStarted;
    if (done == items.length) return PreparationStatus.ready;
    return PreparationStatus.inProgress;
  }

  bool isPast([DateTime? now]) => !examDate.isAfter(now ?? DateTime.now());

  factory ExamModel.fromMap(String id, Map<String, dynamic> map) {
    return ExamModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      subjectId: map['subjectId'] as String?,
      examDate: (map['examDate'] as Timestamp?)?.toDate() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      location: (map['location'] as String?) ?? '',
      topics: (map['topics'] as List?)?.whereType<String>().toList() ??
          const [],
      checklist: (map['checklist'] as List?)
          ?.whereType<Map>()
          .map((m) => ChecklistItem.fromMap(Map<String, dynamic>.from(m)))
          .toList() ??
          const [],
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Fields the edit form can change. The checklist is edited separately.
  Map<String, dynamic> toEditMap() {
    return {
      'title': title,
      'subjectId': subjectId,
      'examDate': Timestamp.fromDate(examDate),
      'location': location,
      'topics': topics,
    };
  }

  /// Every stored field except the timestamps added by the repository.
  Map<String, dynamic> toMap() {
    return {
      ...toEditMap(),
      'preparationStatus': preparationStatus.key,
      'checklist': checklist.map((i) => i.toMap()).toList(),
    };
  }
}