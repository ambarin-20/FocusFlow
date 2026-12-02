import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class SubjectModel {
  const SubjectModel({
    required this.id,
    required this.name,
    required this.color,
    this.courseCode = '',
    this.teacher = '',
    this.credit = 3,
    this.targetHours = 0,
    this.weeklyTargetHours = 0,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String courseCode;

  /// Course teacher (optional).
  final String teacher;
  final double credit;

  /// ARGB value, e.g. 0xFF355C7D.
  final int color;

  /// Total study hours the student wants to reach for this subject.
  final double targetHours;

  /// Study hours wanted per week (Monday to Sunday). 0 means no weekly target.
  final double weeklyTargetHours;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Color get colorValue => Color(color);

  String get creditText => _format(credit);
  String get targetHoursText => _format(targetHours);
  String get weeklyTargetHoursText => _format(weeklyTargetHours);

  static String _format(double value) =>
      value == value.roundToDouble() ? value.toInt().toString() : value.toString();

  factory SubjectModel.fromMap(String id, Map<String, dynamic> map) {
    return SubjectModel(
      id: id,
      name: (map['name'] as String?) ?? '',
      courseCode: (map['courseCode'] as String?) ?? '',
      teacher: (map['teacher'] as String?) ?? '',
      credit: (map['credit'] as num?)?.toDouble() ?? 0,
      color: (map['color'] as num?)?.toInt() ?? 0xFF355C7D,
      targetHours: (map['targetHours'] as num?)?.toDouble() ?? 0,
      weeklyTargetHours: (map['weeklyTargetHours'] as num?)?.toDouble() ?? 0,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  /// Fields written to Firestore (timestamps are added by the repository).
  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'courseCode': courseCode,
      'teacher': teacher,
      'credit': credit,
      'color': color,
      'targetHours': targetHours,
      'weeklyTargetHours': weeklyTargetHours,
    };
  }
}