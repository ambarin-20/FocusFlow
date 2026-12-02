import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/services/ambient_audio_service.dart';
import '../models/study_session_model.dart';
import '../repositories/study_repository.dart';

enum PomodoroMode {
  focus('Focus', 'focus', 5),
  shortBreak('Short Break', 'short_break', 1),
  longBreak('Long Break', 'long_break', 2);

  const PomodoroMode(this.label, this.sessionType, this.minutes);

  final String label;

  /// Value stored in Firestore (`sessionType`).
  final String sessionType;
  final int minutes;

  bool get isFocus => this == PomodoroMode.focus;
}

enum PomodoroStatus { idle, running, paused }

/// A one-time message for the screen to show (snackbar).
class PomodoroNotice {
  const PomodoroNotice(this.message, {this.isError = false});

  final String message;
  final bool isError;
}

class PomodoroProvider extends ChangeNotifier {
  PomodoroProvider({
    StudyRepository? repository,
    AmbientAudioService? audioService,
  })  : _repository = repository ?? StudyRepository(),
        _audioService = audioService ?? AmbientAudioService();

  /// A long break comes after this many focus sessions.
  static const int blocksPerCycle = 4;

  final StudyRepository _repository;
  final AmbientAudioService _audioService;

  String? _uid;
  Timer? _ticker;
  DateTime? _endsAt;
  PomodoroMode _mode = PomodoroMode.focus;
  PomodoroStatus _status = PomodoroStatus.idle;
  int _remainingSeconds = PomodoroMode.focus.minutes * 60;
  int _completedFocus = 0;
  String? _subjectId;
  PomodoroNotice? _notice;

  // Ambient Soundscape state
  AmbientSound? _selectedSound = AmbientSound.rainfall;
  bool _soundMuted = false;
  double _soundVolume = 0.65;

  PomodoroMode get mode => _mode;
  PomodoroStatus get status => _status;
  bool get isRunning => _status == PomodoroStatus.running;
  int get remainingSeconds => _remainingSeconds;
  int get totalSeconds => _mode.minutes * 60;
  String? get subjectId => _subjectId;

  AmbientSound? get selectedSound => _selectedSound;
  bool get soundMuted => _soundMuted;
  double get soundVolume => _soundVolume;
  bool get isSoundPlaying => _audioService.isPlaying && !_soundMuted;

  /// 0.0 at the start, 1.0 when the time is up.
  double get progress {
    final total = totalSeconds;
    if (total <= 0) return 0;
    return ((total - _remainingSeconds) / total).clamp(0.0, 1.0).toDouble();
  }

  /// Which of the 4 blocks we are in (1-4), for "Session 2 of 4".
  int get block {
    if (_mode == PomodoroMode.longBreak) return blocksPerCycle;
    final done = _completedFocus % blocksPerCycle;
    return _mode.isFocus ? done + 1 : (done == 0 ? 1 : done);
  }

  /// Called by the ProxyProvider whenever the logged-in user changes.
  /// It does not notify listeners because it runs during the build phase.
  void bindUser(String? uid) {
    if (uid == _uid) return;
    _stopTicker();
    unawaited(_audioService.stop());
    _uid = uid;
    _mode = PomodoroMode.focus;
    _status = PomodoroStatus.idle;
    _remainingSeconds = _mode.minutes * 60;
    _endsAt = null;
    _completedFocus = 0;
    _subjectId = null;
    _notice = null;
  }

  void selectSubject(String? id) {
    if (id == _subjectId) return;
    _subjectId = id;
    notifyListeners();
  }

  /// Selects a soundscape and starts playing immediately. Tapping the already
  /// active sound toggles mute/unmute.
  Future<void> selectSound(AmbientSound sound) async {
    if (_selectedSound == sound && !_soundMuted && _audioService.isPlaying) {
      _soundMuted = true;
      await _audioService.pause();
      notifyListeners();
      return;
    }

    _selectedSound = sound;
    _soundMuted = false;
    await _audioService.play(sound, volume: _soundVolume);
    notifyListeners();
  }

  Future<void> toggleSoundMute() async {
    if (_selectedSound == null) return;
    _soundMuted = !_soundMuted;
    if (_soundMuted) {
      await _audioService.pause();
    } else {
      await _audioService.play(_selectedSound!, volume: _soundVolume);
    }
    notifyListeners();
  }

  Future<void> setSoundVolume(double value) async {
    _soundVolume = value.clamp(0.0, 1.0);
    await _audioService.setVolume(_soundVolume);
    notifyListeners();
  }

  /// Returns the pending message once, then clears it.
  PomodoroNotice? takeNotice() {
    final notice = _notice;
    _notice = null;
    return notice;
  }

  void setMode(PomodoroMode mode) {
    if (isRunning || mode == _mode) return;
    _switchTo(mode);
    notifyListeners();
  }

  void start() {
    if (isRunning || _uid == null) return;
    _endsAt = DateTime.now().add(Duration(seconds: _remainingSeconds));
    _status = PomodoroStatus.running;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(milliseconds: 500), (_) => _tick());

    if (_selectedSound != null && !_soundMuted) {
      unawaited(_audioService.play(_selectedSound!, volume: _soundVolume));
    }
    notifyListeners();
  }

  void pause() {
    if (!isRunning) return;
    _tick();
    if (!isRunning) return; // the time ran out during this tick
    _stopTicker();
    _status = PomodoroStatus.paused;
    unawaited(_audioService.pause());
    notifyListeners();
  }

  void toggle() => isRunning ? pause() : start();

  void reset() {
    _stopTicker();
    _status = PomodoroStatus.idle;
    _remainingSeconds = totalSeconds;
    unawaited(_audioService.pause());
    notifyListeners();
  }

  /// Jumps to the next mode without saving anything.
  void skip() {
    _stopTicker();
    _switchTo(_mode.isFocus ? PomodoroMode.shortBreak : PomodoroMode.focus);
    unawaited(_audioService.pause());
    notifyListeners();
  }

  void _tick() {
    final end = _endsAt;
    if (end == null) return;
    final left =
    (end.difference(DateTime.now()).inMilliseconds / 1000).ceil();
    if (left <= 0) {
      _remainingSeconds = 0;
      _complete();
    } else if (left != _remainingSeconds) {
      _remainingSeconds = left;
      notifyListeners();
    }
  }

  Future<void> _complete() async {
    final finished = _mode;
    _stopTicker();
    unawaited(_audioService.pause());

    if (!finished.isFocus) {
      _switchTo(PomodoroMode.focus);
      _notice = const PomodoroNotice('Break is over. Ready for the next focus.');
      notifyListeners();
      return;
    }

    _completedFocus++;
    final next = _completedFocus % blocksPerCycle == 0
        ? PomodoroMode.longBreak
        : PomodoroMode.shortBreak;
    _switchTo(next);
    notifyListeners();

    await _saveFocusSession(finished.minutes, next);
  }

  Future<void> _saveFocusSession(int minutes, PomodoroMode next) async {
    final uid = _uid;
    if (uid == null) return;
    final end = DateTime.now();
    final session = StudySessionModel(
      id: '',
      subjectId: _subjectId,
      startTime: end.subtract(Duration(minutes: minutes)),
      endTime: end,
      durationMinutes: minutes,
      sessionType: PomodoroMode.focus.sessionType,
      completed: true,
    );
    try {
      await _repository.addSession(uid, session);
      _notice = PomodoroNotice(
        'Focus session saved. Time for a ${next.label.toLowerCase()}.',
      );
    } catch (e) {
      debugPrint('Saving study session failed: $e');
      _notice = const PomodoroNotice(
        'Session finished, but it could not be saved.',
        isError: true,
      );
    }
    notifyListeners();
  }

  void _switchTo(PomodoroMode mode) {
    _mode = mode;
    _status = PomodoroStatus.idle;
    _remainingSeconds = mode.minutes * 60;
    _endsAt = null;
  }

  void _stopTicker() {
    _ticker?.cancel();
    _ticker = null;
    _endsAt = null;
  }

  @override
  void dispose() {
    _ticker?.cancel();
    unawaited(_audioService.dispose());
    super.dispose();
  }
}