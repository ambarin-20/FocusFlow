import 'package:flutter/material.dart';

import '../models/ai_message_model.dart';
import '../services/ai_service.dart';

enum AiMode {
  suggest(
    'Suggestions',
    Icons.lightbulb_outline_rounded,
    'Ask for study suggestions (e.g. what to study first)',
    'Give prioritized study suggestions based on the student data. Question: ',
  ),
  revise(
    'Revision',
    Icons.replay_rounded,
    'Ask for a revision strategy (e.g. for an exam)',
    'Give a clear step-by-step revision strategy. Question: ',
  ),
  explain(
    'Explain',
    Icons.school_outlined,
    'Type a topic to be explained simply',
    'Explain this topic simply with a short example. Topic: ',
  ),
  practice(
    'Practice',
    Icons.quiz_outlined,
    'Type a topic to get practice questions',
    'Create 5 practice questions with short answers at the end. Topic: ',
  );

  const AiMode(this.label, this.icon, this.hint, this.instruction);
  final String label;
  final IconData icon;
  final String hint;
  final String instruction;
}

class AiProvider extends ChangeNotifier {
  AiProvider({AiService? service}) : _service = service ?? AiService();

  static const int maxInput = 1000;
  static const int sessionLimit = 40;

  final AiService _service;
  final List<AiMessage> _messages = [];
  String? _uid;
  AiMode _mode = AiMode.suggest;
  bool _isSending = false;
  int _used = 0;
  bool _disposed = false;

  List<AiMessage> get messages => List.unmodifiable(_messages);
  AiMode get mode => _mode;
  bool get isSending => _isSending;
  int get remaining => (sessionLimit - _used).clamp(0, sessionLimit);
  bool get limitReached => _used >= sessionLimit;

  void bindUser(String? uid) {
    if (uid == _uid) return;
    _uid = uid;
    _messages.clear();
    _isSending = false;
    _used = 0;
  }

  void setMode(AiMode mode) {
    if (_mode == mode) return;
    _mode = mode;
    notifyListeners();
  }

  void clear() {
    if (_isSending) return;
    _messages.clear();
    notifyListeners();
  }

  Future<void> send(String text, String studyContext) async {
    final question = text.trim();
    if (question.isEmpty || _isSending || _uid == null) return;
    if (limitReached) {
      _messages.add(const AiMessage(
        role: AiRole.assistant,
        text: 'You reached the AI limit for this session. Sign in again later to continue.',
        isError: true,
      ));
      notifyListeners();
      return;
    }
    final trimmed = question.length > maxInput
        ? question.substring(0, maxInput)
        : question;

    final history = List<AiMessage>.of(_messages);
    _messages.add(AiMessage(role: AiRole.user, text: trimmed));
    _isSending = true;
    _used++;
    notifyListeners();

    final prompt = '$studyContext\n\n${_mode.instruction}$trimmed';
    try {
      final answer = await _service.ask(history: history, prompt: prompt);
      _messages.add(AiMessage(role: AiRole.assistant, text: answer));
    } on AiServiceException catch (e) {
      _used--;
      _messages.add(
        AiMessage(role: AiRole.assistant, text: e.message, isError: true),
      );
    } finally {
      _isSending = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}