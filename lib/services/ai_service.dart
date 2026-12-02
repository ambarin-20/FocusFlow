import 'dart:async';

import 'package:firebase_ai/firebase_ai.dart';

import '../models/ai_message_model.dart';
import '../models/exam_model.dart';
import '../models/subject_model.dart';
import '../models/task_model.dart';

/// Single place to change the model (check Firebase AI Logic docs if it changes).
const String kAiModelName = 'gemini-3.8-flash';

class AiServiceException implements Exception {
  const AiServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}

const String _systemPrompt =
    'You are FocusFlow AI, a friendly study assistant for a university student. '
    'Give practical, accurate, concise help: study suggestions, revision '
    'strategies, topic explanations and practice questions. '
    'Use plain text only: no markdown symbols like ** or #. '
    'Use short paragraphs and simple numbered lines (1. 2. 3.) when listing. '
    'When the student data is provided, use it; never invent deadlines, '
    'subjects or exams that are not in the data. If something is unclear, '
    'say what you assume. Keep answers under about 300 words unless asked.';

class AiService {
  GenerativeModel? _model;

  GenerativeModel get _generative => _model ??= FirebaseAI.googleAI()
      .generativeModel(
    model: kAiModelName,
    systemInstruction: Content.system(_systemPrompt),
    generationConfig: GenerationConfig(
      temperature: 0.6,
      maxOutputTokens: 1024,
    ),
  );

  Future<String> ask({
    required List<AiMessage> history,
    required String prompt,
  }) async {
    try {
      final past = history.where((m) => !m.isError).toList();
      final recent = past.length > 10 ? past.sublist(past.length - 10) : past;
      final chat = _generative.startChat(
        history: [
          for (final m in recent)
            if (m.role == AiRole.user)
              Content.text(m.text)
            else
              Content('model', [TextPart(m.text)]),
        ],
      );
      final response = await chat
          .sendMessage(Content.text(prompt))
          .timeout(const Duration(seconds: 45));
      final text = response.text?.trim();
      if (text == null || text.isEmpty) {
        throw const AiServiceException(
          'The assistant returned no answer. Please try again.',
        );
      }
      return text;
    } on AiServiceException {
      rethrow;
    } on TimeoutException {
      throw const AiServiceException(
        'The assistant took too long to reply. Check your connection and try again.',
      );
    } catch (e) {
      throw AiServiceException(_friendly(e));
    }
  }

  String _friendly(Object e) {
    final raw = e.toString().toLowerCase();
    if (raw.contains('quota') || raw.contains('429') || raw.contains('rate')) {
      return 'AI usage limit reached for now. Please try again later.';
    }
    if (raw.contains('permission') ||
        raw.contains('403') ||
        raw.contains('not enabled') ||
        raw.contains('api has not been used') ||
        raw.contains('app check')) {
      return 'AI is not enabled for this project yet. Enable Firebase AI Logic '
          '(Gemini Developer API) in the Firebase Console.';
    }
    if (raw.contains('not found') || raw.contains('404')) {
      return 'The AI model name is not available. Update kAiModelName.';
    }
    if (raw.contains('network') ||
        raw.contains('socket') ||
        raw.contains('unavailable') ||
        raw.contains('failed host')) {
      return 'No connection to the assistant. Check your internet and retry.';
    }
    return 'Something went wrong while contacting the assistant. Please try again.';
  }
}

/// Builds a short text summary of the student's REAL data for the prompt.
String buildStudyContext({
  required List<SubjectModel> subjects,
  required List<ExamModel> exams,
  required List<TaskModel> tasks,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  String d(DateTime x) =>
      '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  final names = {for (final s in subjects) s.id: s.name};

  final upcomingExams = exams.where((e) => !e.examDate.isBefore(today)).toList()
    ..sort((a, b) => a.examDate.compareTo(b.examDate));
  final pendingTasks = tasks.where((t) => !t.isCompleted).toList()
    ..sort((a, b) => a.deadline.compareTo(b.deadline));

  final buf = StringBuffer('Student data (today is ${d(today)}):\n');
  if (subjects.isEmpty && upcomingExams.isEmpty && pendingTasks.isEmpty) {
    buf.write('No subjects, exams or tasks saved yet.');
    return buf.toString();
  }
  if (subjects.isNotEmpty) {
    buf.writeln(
      'Subjects: ${subjects.take(8).map((s) => s.name).join(', ')}',
    );
  }
  if (upcomingExams.isNotEmpty) {
    buf.writeln('Upcoming exams:');
    for (final e in upcomingExams.take(5)) {
      final subject = names[e.subjectId] ?? 'no subject';
      final topics = e.topics.isEmpty ? '' : ' topics: ${e.topics.take(6).join(', ')};';
      buf.writeln(
        '- ${e.title} ($subject) on ${d(e.examDate)};$topics '
            'checklist ${e.checklistDone}/${e.checklistTotal} done',
      );
    }
  }
  if (pendingTasks.isNotEmpty) {
    buf.writeln('Pending tasks:');
    for (final t in pendingTasks.take(8)) {
      final subject = names[t.subjectId] ?? 'no subject';
      buf.writeln(
        '- ${t.title} ($subject), due ${d(t.deadline)}, priority ${t.priority.label}',
      );
    }
  }
  return buf.toString().trimRight();
}