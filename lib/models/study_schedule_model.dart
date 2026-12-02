import 'package:cloud_firestore/cloud_firestore.dart';

enum ScheduleStatus {
  scheduled('scheduled', 'Scheduled'),
  completed('completed', 'Completed'),
  missed('missed', 'Missed'),
  cancelled('cancelled', 'Cancelled');

  const ScheduleStatus(this.key, this.label);

  final String key;
  final String label;

  static ScheduleStatus fromKey(String? key) => ScheduleStatus.values.firstWhere(
        (s) => s.key == key,
    orElse: () => ScheduleStatus.scheduled,
  );
}

enum ScheduleSource {
  manual('manual', 'Manual'),
  smartPlanner('smart_planner', 'Rule Engine'),
  rescheduled('rescheduled', 'Rescheduled');

  const ScheduleSource(this.key, this.label);

  final String key;
  final String label;

  static ScheduleSource fromKey(String? key) => ScheduleSource.values.firstWhere(
        (s) => s.key == key,
    orElse: () => ScheduleSource.manual,
  );
}

class StudyScheduleModel {
  const StudyScheduleModel({
    required this.id,
    required this.title,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    this.subjectId,
    this.taskId,
    this.examId,
    this.status = ScheduleStatus.scheduled,
    this.source = ScheduleSource.manual,
    this.notes = '',
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String? subjectId;
  final String? taskId;
  final String? examId;
  final DateTime startTime;
  final DateTime endTime;
  final int durationMinutes;
  final ScheduleStatus status;
  final ScheduleSource source;
  final String notes;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool isMissedAt([DateTime? now]) {
    if (status == ScheduleStatus.missed) return true;
    if (status != ScheduleStatus.scheduled) return false;
    return endTime.isBefore(now ?? DateTime.now());
  }

  bool overlapsWith(DateTime otherStart, DateTime otherEnd) {
    return startTime.isBefore(otherEnd) && endTime.isAfter(otherStart);
  }

  StudyScheduleModel copyWith({
    String? id,
    String? title,
    String? subjectId,
    String? taskId,
    String? examId,
    DateTime? startTime,
    DateTime? endTime,
    int? durationMinutes,
    ScheduleStatus? status,
    ScheduleSource? source,
    String? notes,
  }) {
    return StudyScheduleModel(
      id: id ?? this.id,
      title: title ?? this.title,
      subjectId: subjectId ?? this.subjectId,
      taskId: taskId ?? this.taskId,
      examId: examId ?? this.examId,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      status: status ?? this.status,
      source: source ?? this.source,
      notes: notes ?? this.notes,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  factory StudyScheduleModel.fromMap(String id, Map<String, dynamic> map) {
    final start = (map['startTime'] as Timestamp?)?.toDate() ??
        DateTime.fromMillisecondsSinceEpoch(0);
    final end = (map['endTime'] as Timestamp?)?.toDate() ??
        start.add(const Duration(minutes: 50));
    final computedMinutes = end.difference(start).inMinutes;

    return StudyScheduleModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      subjectId: map['subjectId'] as String?,
      taskId: map['taskId'] as String?,
      examId: map['examId'] as String?,
      startTime: start,
      endTime: end,
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ??
          (computedMinutes > 0 ? computedMinutes : 50),
      status: ScheduleStatus.fromKey(map['status'] as String?),
      source: ScheduleSource.fromKey(map['source'] as String?),
      notes: (map['notes'] as String?) ?? '',
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'subjectId': subjectId,
      'taskId': taskId,
      'examId': examId,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'durationMinutes': durationMinutes,
      'status': status.key,
      'source': source.key,
      'notes': notes,
    };
  }
}