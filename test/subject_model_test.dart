import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow/models/subject_model.dart';

void main() {
  group('SubjectModel', () {
    test('fromMap reads every field', () {
      final subject = SubjectModel.fromMap('abc', {
        'name': 'Data Structures',
        'courseCode': 'CSE225',
        'credit': 3,
        'color': 0xFF355C7D,
        'targetHours': 45.5,
      });

      expect(subject.id, 'abc');
      expect(subject.name, 'Data Structures');
      expect(subject.courseCode, 'CSE225');
      expect(subject.credit, 3.0);
      expect(subject.colorValue, const Color(0xFF355C7D));
      expect(subject.targetHours, 45.5);
    });

    test('fromMap falls back to safe defaults', () {
      final subject = SubjectModel.fromMap('x', {});
      expect(subject.name, '');
      expect(subject.courseCode, '');
      expect(subject.credit, 0);
      expect(subject.targetHours, 0);
    });

    test('toMap contains only the fields stored in Firestore', () {
      const subject = SubjectModel(
        id: 'ignored',
        name: 'Physics',
        courseCode: 'PHY107',
        credit: 1.5,
        color: 0xFF26A69A,
        targetHours: 20,
      );

      expect(subject.toMap(), {
        'name': 'Physics',
        'courseCode': 'PHY107',
        'credit': 1.5,
        'color': 0xFF26A69A,
        'targetHours': 20.0,
      });
    });

    test('number texts drop a useless .0', () {
      const subject = SubjectModel(
        id: 'a',
        name: 'A',
        color: 0xFF000000,
        credit: 3,
        targetHours: 12.5,
      );
      expect(subject.creditText, '3');
      expect(subject.targetHoursText, '12.5');
    });
  });
}