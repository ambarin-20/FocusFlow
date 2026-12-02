import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow/features/tasks/task_utils.dart';
import 'package:focusflow/models/task_model.dart';

void main() {
  group('TaskModel', () {
    test('fromMap reads every field', () {
      final task = TaskModel.fromMap('t1', {
        'title': 'Lab report 3',
        'description': 'Circuits',
        'subjectId': 's1',
        'category': 'lab',
        'priority': 'high',
        'deadline': Timestamp.fromDate(DateTime(2026, 11, 20, 18, 30)),
        'estimatedMinutes': 90,
        'status': 'pending',
        'completedAt': null,
      });

      expect(task.id, 't1');
      expect(task.title, 'Lab report 3');
      expect(task.subjectId, 's1');
      expect(task.category, TaskCategory.lab);
      expect(task.priority, TaskPriority.high);
      expect(task.deadline, DateTime(2026, 11, 20, 18, 30));
      expect(task.estimatedMinutes, 90);
      expect(task.isPending, isTrue);
      expect(task.completedAt, isNull);
    });

    test('unknown keys fall back to safe defaults', () {
      final task = TaskModel.fromMap('t2', {
        'category': 'nonsense',
        'priority': 'urgent',
        'status': 'weird',
      });
      expect(task.category, TaskCategory.other);
      expect(task.priority, TaskPriority.medium);
      expect(task.status, TaskStatus.pending);
    });

    test('only pending tasks past their deadline are overdue', () {
      final now = DateTime(2026, 11, 16, 12);
      final late = TaskModel(
        id: 'a',
        title: 'A',
        deadline: DateTime(2026, 11, 16, 9),
      );
      final future = TaskModel(
        id: 'b',
        title: 'B',
        deadline: DateTime(2026, 11, 17, 9),
      );
      final doneLate = TaskModel(
        id: 'c',
        title: 'C',
        deadline: DateTime(2026, 11, 16, 9),
        status: TaskStatus.completed,
        completedAt: DateTime(2026, 11, 16, 8),
      );

      expect(late.isOverdue(now), isTrue);
      expect(future.isOverdue(now), isFalse);
      expect(doneLate.isOverdue(now), isFalse);
    });

    test('toEditMap never contains the status', () {
      final task = TaskModel(
        id: 'a',
        title: 'A',
        deadline: DateTime(2026, 11, 16, 9),
      );
      expect(task.toEditMap().containsKey('status'), isFalse);
      expect(task.toMap()['status'], 'pending');
      expect(task.toMap()['completedAt'], isNull);
    });
  });

  group('dueLabel', () {
    final now = DateTime(2026, 11, 16, 10);

    TaskModel pending(DateTime deadline) =>
        TaskModel(id: 'x', title: 'X', deadline: deadline);

    test('overdue wording', () {
      expect(
        dueLabel(pending(DateTime(2026, 11, 14, 10)), now),
        'Overdue by 2 days',
      );
      expect(
        dueLabel(pending(DateTime(2026, 11, 16, 7)), now),
        'Overdue by 3 hours',
      );
      expect(
        dueLabel(pending(DateTime(2026, 11, 16, 9)), now),
        'Overdue by 1 hour',
      );
    });

    test('today, tomorrow and later', () {
      expect(
        dueLabel(pending(DateTime(2026, 11, 16, 23, 59)), now),
        startsWith('Due today'),
      );
      expect(
        dueLabel(pending(DateTime(2026, 11, 17, 9)), now),
        startsWith('Due tomorrow'),
      );
      expect(
        dueLabel(pending(DateTime(2026, 11, 20, 9)), now),
        startsWith('Due Fri, 20 Nov'),
      );
    });

    test('completed tasks show a completed label', () {
      final done = TaskModel(
        id: 'y',
        title: 'Y',
        deadline: DateTime(2026, 11, 16, 9),
        status: TaskStatus.completed,
        completedAt: DateTime(2026, 11, 15, 20),
      );
      expect(dueLabel(done, now), startsWith('Completed'));
    });
  });
}