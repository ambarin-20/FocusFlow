import 'package:cloud_firestore/cloud_firestore.dart';

class StudySessionModel {
  const StudySessionModel({
    required this.id,
    required this.startTime,
    required this.endTime,
    required this.durationMinutes,
    required this.sessionType,
    required this.completed,
    this.subjectId,
    this.scheduleId,
    this.createdAt,
  });

  final String id;
  final String? subjectId;
  final String? scheduleId;
  final DateTime startTime;
  final DateTime endTime;
  final int durationMinutes;

  /// 'focus', 'short_break' or 'long_break'.
  final String sessionType;
  final bool completed;
  final DateTime? createdAt;

  /// Only completed focus sessions count as study time.
  bool get isCompletedFocus => completed && sessionType == 'focus';

  factory StudySessionModel.fromMap(String id, Map<String, dynamic> map) {
    final start = (map['startTime'] as Timestamp?)?.toDate() ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return StudySessionModel(
      id: id,
      subjectId: map['subjectId'] as String?,
      scheduleId: map['scheduleId'] as String?,
      startTime: start,
      endTime: (map['endTime'] as Timestamp?)?.toDate() ?? start,
      durationMinutes: (map['durationMinutes'] as num?)?.toInt() ?? 0,
      sessionType: (map['sessionType'] as String?) ?? 'focus',
      completed: (map['completed'] as bool?) ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Fields written to Firestore (createdAt is added by the repository).
  Map<String, dynamic> toMap() {
    return {
      'subjectId': subjectId,
      'scheduleId': scheduleId,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'durationMinutes': durationMinutes,
      'sessionType': sessionType,
      'completed': completed,
    };
  }
}