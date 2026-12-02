import 'package:flutter/material.dart';

import '../../../providers/pomodoro_provider.dart';
import 'pomodoro_dial.dart';

/// Focus / Short Break / Long Break switch.
class ModeSelector extends StatelessWidget {
  const ModeSelector({
    super.key,
    required this.mode,
    required this.enabled,
    required this.onChanged,
  });

  final PomodoroMode mode;

  /// False while the timer is running.
  final bool enabled;
  final ValueChanged<PomodoroMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          for (final m in PomodoroMode.values)
            Expanded(
              child: _ModeButton(
                mode: m,
                selected: m == mode,
                enabled: enabled,
                onTap: () => onChanged(m),
              ),
            ),
        ],
      ),
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
    required this.mode,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final PomodoroMode mode;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ModePalette.of(mode);
    final textColor =
    selected ? Colors.white : theme.colorScheme.onSurface.withValues(alpha: 0.65);

    return Opacity(
      opacity: enabled || selected ? 1 : 0.45,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: enabled && !selected ? onTap : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: selected ? LinearGradient(colors: palette.colors) : null,
            boxShadow: selected
                ? [
              BoxShadow(
                color: palette.end.withValues(alpha: 0.30),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ]
                : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  mode.label,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: textColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Text(
                '${mode.minutes} min',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: textColor.withValues(alpha: selected ? 0.9 : 0.8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}