import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow/features/pomodoro/widgets/pomodoro_dial.dart';
import 'package:focusflow/models/study_session_model.dart';
import 'package:focusflow/providers/pomodoro_provider.dart';
import 'package:focusflow/repositories/study_repository.dart';

class _FakeRepository implements StudyRepository {
  @override
  Future<void> addSession(String uid, StudySessionModel session) async {}

  @override
  Stream<List<StudySessionModel>> watchAllSessions(String uid) =>
      const Stream.empty();

  @override
  Stream<List<StudySessionModel>> watchSessionsSince(
      String uid,
      DateTime since,
      ) =>
      const Stream.empty();
}

void main() {
  PomodoroProvider create({String? uid = 'u1'}) {
    final provider = PomodoroProvider(repository: _FakeRepository());
    provider.bindUser(uid);
    return provider;
  }

  test('starts idle on a 25 minute focus session', () {
    final p = create();
    expect(p.mode, PomodoroMode.focus);
    expect(p.status, PomodoroStatus.idle);
    expect(p.remainingSeconds, 25 * 60);
    expect(p.block, 1);
    expect(p.progress, 0);
  });

  test('setMode changes the length of the timer', () {
    final p = create();
    p.setMode(PomodoroMode.shortBreak);
    expect(p.remainingSeconds, 5 * 60);
    p.setMode(PomodoroMode.longBreak);
    expect(p.remainingSeconds, 15 * 60);
  });

  test('skip goes focus -> short break -> focus', () {
    final p = create();
    p.skip();
    expect(p.mode, PomodoroMode.shortBreak);
    p.skip();
    expect(p.mode, PomodoroMode.focus);
  });

  test('start and pause change the status; reset goes back to idle', () {
    final p = create();
    p.start();
    expect(p.isRunning, isTrue);
    p.pause();
    expect(p.status, PomodoroStatus.paused);
    p.reset();
    expect(p.status, PomodoroStatus.idle);
    expect(p.remainingSeconds, 25 * 60);
  });

  test('the mode cannot be changed while the timer runs', () {
    final p = create();
    p.start();
    p.setMode(PomodoroMode.longBreak);
    expect(p.mode, PomodoroMode.focus);
    p.pause();
  });

  test('start does nothing without a logged-in user', () {
    final p = create(uid: null);
    p.start();
    expect(p.status, PomodoroStatus.idle);
  });

  test('bindUser with a new user resets everything', () {
    final p = create();
    p.selectSubject('math');
    p.skip();
    p.bindUser('u2');
    expect(p.mode, PomodoroMode.focus);
    expect(p.subjectId, isNull);
  });

  test('formatClock pads minutes and seconds', () {
    expect(formatClock(1500), '25:00');
    expect(formatClock(65), '01:05');
    expect(formatClock(0), '00:00');
  });
}