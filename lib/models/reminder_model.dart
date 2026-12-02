import 'package:cloud_firestore/cloud_firestore.dart';

enum ReminderRepeat {
  none('none', 'Once'),
  daily('daily', 'Daily'),
  weekly('weekly', 'Weekly');

  const ReminderRepeat(this.key, this.label);

  final String key;
  final String label;

  static ReminderRepeat fromKey(String? key) {
    return ReminderRepeat.values.firstWhere(
          (r) => r.key == key,
      orElse: () => ReminderRepeat.none,
    );
  }
}

enum ReminderCategory {
  study('study', 'Study'),
  personal('personal', 'Personal');

  const ReminderCategory(this.key, this.label);

  final String key;
  final String label;

  static ReminderCategory fromKey(String? key) {
    return ReminderCategory.values.firstWhere(
          (c) => c.key == key,
      orElse: () => ReminderCategory.personal,
    );
  }
}

class ReminderModel {
  const ReminderModel({
    required this.id,
    required this.title,
    required this.remindAt,
    this.note = '',
    this.category = ReminderCategory.personal,
    this.repeat = ReminderRepeat.none,
    this.isDone = false,
    this.completedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String note;
  final ReminderCategory category;
  final DateTime remindAt;
  final ReminderRepeat repeat;
  final bool isDone;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool isOverdue([DateTime? now]) =>
      !isDone && remindAt.isBefore(now ?? DateTime.now());

  /// The next time a repeating reminder fires after the current one.
  /// For a reminder that does not repeat, this is the same time.
  DateTime nextOccurrence([DateTime? from]) {
    if (repeat == ReminderRepeat.none) return remindAt;
    final now = from ?? DateTime.now();
    final step = repeat == ReminderRepeat.daily ? 1 : 7;
    var next = _plusDays(remindAt, step);
    while (!next.isAfter(now)) {
      next = _plusDays(next, step);
    }
    return next;
  }

  static DateTime _plusDays(DateTime d, int days) =>
      DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

  factory ReminderModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime? date(Object? value) =>
        value is Timestamp ? value.toDate() : null;

    return ReminderModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      note: (map['note'] as String?) ?? '',
      category: ReminderCategory.fromKey(map['category'] as String?),
      remindAt: date(map['remindAt']) ?? DateTime.now(),
      repeat: ReminderRepeat.fromKey(map['repeat'] as String?),
      isDone: (map['isDone'] as bool?) ?? false,
      completedAt: date(map['completedAt']),
      createdAt: date(map['createdAt']),
      updatedAt: date(map['updatedAt']),
    );
  }

  /// Fields for a new reminder (timestamps are added by the repository).
  Map<String, dynamic> toMap() => {
    'title': title,
    'note': note,
    'category': category.key,
    'remindAt': Timestamp.fromDate(remindAt),
    'repeat': repeat.key,
    'isDone': false,
    'completedAt': null,
  };

  /// Fields the edit form can change.
  Map<String, dynamic> toEditMap() => {
    'title': title,
    'note': note,
    'category': category.key,
    'remindAt': Timestamp.fromDate(remindAt),
    'repeat': repeat.key,
  };
}