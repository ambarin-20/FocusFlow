import 'package:flutter/material.dart';

import '../../../providers/pomodoro_provider.dart';
import 'pomodoro_dial.dart';

/// Reset, play/pause and skip buttons.
class TimerControls extends StatelessWidget {
  const TimerControls({
    super.key,
    required this.mode,
    required this.status,
    required this.onReset,
    required this.onToggle,
    required this.onSkip,
    this.phase,
  });

  final PomodoroMode mode;
  final PomodoroStatus status;
  final VoidCallback onReset;
  final VoidCallback onToggle;
  final VoidCallback onSkip;
  final TimerPhaseColors? phase;

  @override
  Widget build(BuildContext context) {
    final palette = ModePalette.of(mode);
    final running = status == PomodoroStatus.running;
    final gradientColors =
    phase != null ? [phase!.secondary, phase!.primary] : palette.colors;
    final shadowColor = phase?.primary ?? palette.end;

    return Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SquareButton(icon: Icons.replay, tooltip: 'Reset', onTap: onReset),
            const SizedBox(width: 20),
            Tooltip(
              message: running ? 'Pause' : 'Start',
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOut,
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(30),
                  gradient: LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: gradientColors,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: shadowColor.withValues(alpha: 0.35),
                      blurRadius: 22,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(30),
                    onTap: onToggle,
                    child: Icon(
                      running ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      size: 46,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 20),
            _SquareButton(
              icon: Icons.skip_next_rounded,
              tooltip: 'Skip',
              onTap: onSkip,
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareButton extends StatelessWidget {
  const _SquareButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFCBD5E1)),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Icon(icon, size: 26, color: const Color(0xFF606F86)),
          ),
        ),
      ),
    );
  }
}