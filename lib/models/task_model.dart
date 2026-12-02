import 'package:cloud_firestore/cloud_firestore.dart';

enum TaskPriority {
  high('high', 'High'),
  medium('medium', 'Medium'),
  low('low', 'Low');

  const TaskPriority(this.key, this.label);

  final String key;
  final String label;

  static TaskPriority fromKey(String? key) => TaskPriority.values.firstWhere(
        (p) => p.key == key,
    orElse: () => TaskPriority.medium,
  );
}

enum TaskStatus {
  pending('pending'),
  inProgress('in_progress'),
  completed('completed'),
  cancelled('cancelled');

  const TaskStatus(this.key);

  final String key;

  static TaskStatus fromKey(String? key) => TaskStatus.values.firstWhere(
        (s) => s.key == key,
    orElse: () => TaskStatus.pending,
  );
}

enum TaskCategory {
  assignment('assignment', 'Assignment'),
  quiz('quiz', 'Quiz'),
  project('project', 'Project'),
  lab('lab', 'Lab report'),
  reading('reading', 'Reading'),
  revision('revision', 'Revision'),
  other('other', 'Other');

  const TaskCategory(this.key, this.label);

  final String key;
  final String label;

  static TaskCategory fromKey(String? key) => TaskCategory.values.firstWhere(
        (c) => c.key == key,
    orElse: () => TaskCategory.other,
  );
}

class TaskModel {
  const TaskModel({
    required this.id,
    required this.title,
    required this.deadline,
    this.description = '',
    this.subjectId,
    this.category = TaskCategory.assignment,
    this.customCategory = '',
    this.priority = TaskPriority.medium,
    this.estimatedMinutes = 60,
    this.status = TaskStatus.pending,
    this.completedAt,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final String? subjectId;
  final TaskCategory category;

  /// Name typed by the student when the category is "Other".
  final String customCategory;
  final TaskPriority priority;
  final DateTime deadline;
  final int estimatedMinutes;
  final TaskStatus status;
  final DateTime? completedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Open task: not started yet, or in progress.
  bool get isPending =>
      status == TaskStatus.pending || status == TaskStatus.inProgress;
  bool get isInProgress => status == TaskStatus.inProgress;
  bool get isCompleted => status == TaskStatus.completed;

  /// The category name shown in the app: the custom name for "Other",
  /// otherwise the normal label.
  String get categoryLabel {
    final custom = customCategory.trim();
    return category == TaskCategory.other && custom.isNotEmpty
        ? custom
        : category.label;
  }

  /// Overdue is never stored: it is a pending task whose deadline has passed.
  bool isOverdue([DateTime? now]) =>
      isPending && deadline.isBefore(now ?? DateTime.now());

  factory TaskModel.fromMap(String id, Map<String, dynamic> map) {
    return TaskModel(
      id: id,
      title: (map['title'] as String?) ?? '',
      description: (map['description'] as String?) ?? '',
      subjectId: map['subjectId'] as String?,
      category: TaskCategory.fromKey(map['category'] as String?),
      customCategory: (map['customCategory'] as String?) ?? '',
      priority: TaskPriority.fromKey(map['priority'] as String?),
      deadline: (map['deadline'] as Timestamp?)?.toDate() ??
          DateTime.fromMillisecondsSinceEpoch(0),
      estimatedMinutes: (map['estimatedMinutes'] as num?)?.toInt() ?? 60,
      status: TaskStatus.fromKey(map['status'] as String?),
      completedAt: (map['completedAt'] as Timestamp?)?.toDate(),
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Fields the edit form can change. Status is never touched by editing.
  Map<String, dynamic> toEditMap() {
    return {
      'title': title,
      'description': description,
      'subjectId': subjectId,
      'category': category.key,
      'customCategory':
      category == TaskCategory.other ? customCategory.trim() : '',
      'priority': priority.key,
      'deadline': Timestamp.fromDate(deadline),
      'estimatedMinutes': estimatedMinutes,
    };
  }

  /// Every stored field except the timestamps added by the repository.
  Map<String, dynamic> toMap() {
    final done = completedAt;
    return {
      ...toEditMap(),
      'status': status.key,
      'completedAt': done == null ? null : Timestamp.fromDate(done),
    };
  }
}