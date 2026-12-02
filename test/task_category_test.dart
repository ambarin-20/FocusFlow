import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow/models/task_model.dart';

void main() {
  final deadline = DateTime(2026, 11, 20, 9);

  test('Other with a custom name shows the custom name', () {
    final task = TaskModel(
      id: 'a',
      title: 'A',
      deadline: deadline,
      category: TaskCategory.other,
      customCategory: 'Presentation',
    );
    expect(task.categoryLabel, 'Presentation');
  });

  test('Other without a custom name shows Other', () {
    final task = TaskModel(
      id: 'a',
      title: 'A',
      deadline: deadline,
      category: TaskCategory.other,
      customCategory: '   ',
    );
    expect(task.categoryLabel, 'Other');
  });

  test('the custom name is ignored for built-in categories', () {
    final task = TaskModel(
      id: 'a',
      title: 'A',
      deadline: deadline,
      category: TaskCategory.quiz,
      customCategory: 'Leftover text',
    );
    expect(task.categoryLabel, 'Quiz');
    expect(task.toEditMap()['customCategory'], '');
  });

  test('toEditMap stores the trimmed custom name for Other', () {
    final task = TaskModel(
      id: 'a',
      title: 'A',
      deadline: deadline,
      category: TaskCategory.other,
      customCategory: '  Viva  ',
    );
    expect(task.toEditMap()['customCategory'], 'Viva');
  });

  test('fromMap reads the custom category and defaults to empty', () {
    final withCustom = TaskModel.fromMap('x', {
      'category': 'other',
      'customCategory': 'Group work',
    });
    final without = TaskModel.fromMap('y', {'category': 'other'});

    expect(withCustom.categoryLabel, 'Group work');
    expect(without.customCategory, '');
  });
}