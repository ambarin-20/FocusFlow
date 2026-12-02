import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/aurora_glass_card.dart';
import '../analytics_insights.dart';

String _hhmm(int hour) => '${hour.toString().padLeft(2, '0')}:00';

class BestFocusTimeCard extends StatefulWidget {
  const BestFocusTimeCard({
    super.key,
    required this.window,
    this.appliedStart,
    this.appliedEnd,
    this.onApply,
  });

  final FocusWindow? window;

  /// Study window currently saved in the profile ("HH:mm").
  final String? appliedStart;
  final String? appliedEnd;

  /// Saves the study window. Receives "HH:mm" strings.
  final Future<void> Function(String start, String end)? onApply;

  @override
  State<BestFocusTimeCard> createState() => _BestFocusTimeCardState();
}

class _BestFocusTimeCardState extends State<BestFocusTimeCard> {
  bool _busy = false;

  Future<void> _apply(int start, int end) async {
    final onApply = widget.onApply;
    if (onApply == null || _busy) return;
    setState(() => _busy = true);
    try {
      await onApply(_hhmm(start), _hhmm(end));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.window;
    return AuroraGlassCard(
      accentColor: const Color(0xFFF59E0B),
      secondaryColor: const Color(0xFFFBBF24),
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text(
                'BEST FOCUS TIME',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              Spacer(),
              Icon(Icons.bolt_rounded, size: 18, color: Color(0xFFFBBF24)),
            ],
          ),
          const SizedBox(height: 10),
          if (w == null) ...[
            const Text(
              'Not enough data yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Complete at least $minSessionsForFocusWindow focus sessions and '
              'we will show the hours when you focus best.',
              style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
            ),
          ] else ...[
            Text(
              '${hourLabel(w.startHour)} \u2013 ${hourLabel(w.endHour)}',
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${w.sharePercent}% of your focus time happens here '
              '(${w.sessionCount} sessions)',
              style: const TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
            ),
            const SizedBox(height: 14),
            _HourBars(window: w),
            const SizedBox(height: 6),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _AxisLabel('12 AM'),
                _AxisLabel('6 AM'),
                _AxisLabel('12 PM'),
                _AxisLabel('6 PM'),
                _AxisLabel('12 AM'),
              ],
            ),
            const SizedBox(height: 10),
            const Row(
              children: [
                Icon(
                  Icons.tips_and_updates_rounded,
                  size: 14,
                  color: Color(0xFFFBBF24),
                ),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Plan your hardest subject in this window.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFFBBF24),
                    ),
                  ),
                ),
              ],
            ),
            if (widget.onApply != null) ..._applySection(w),
          ],
        ],
      ),
    );
  }

  List<Widget> _applySection(FocusWindow w) {
    // Best window padded by one hour on each side, kept inside the day.
    final start = math.max(0, w.startHour - 1);
    final end = math.min(23, w.endHour + 1);
    final alreadySet = widget.appliedStart == _hhmm(start) &&
        widget.appliedEnd == _hhmm(end);
    return [
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFFFBBF24),
            foregroundColor: const Color(0xFF1F2937),
            disabledBackgroundColor: const Color(0x33FFFFFF),
            disabledForegroundColor: const Color(0xFFCBD5E1),
          ),
          onPressed: alreadySet || _busy ? null : () => _apply(start, end),
          icon: _busy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Icon(
                  alreadySet
                      ? Icons.check_circle_rounded
                      : Icons.schedule_rounded,
                  size: 18,
                ),
          label: Text(
            alreadySet
                ? 'Planner already uses this window'
                : 'Use ${hourLabel(start)} \u2013 ${hourLabel(end)} as my study window',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
      ),
    ];
  }
}

class _HourBars extends StatelessWidget {
  const _HourBars({required this.window});

  final FocusWindow window;

  @override
  Widget build(BuildContext context) {
    const maxHeight = 64.0;
    final maxMinutes = window.hourMinutes.reduce(math.max);
    return SizedBox(
      height: maxHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var h = 0; h < 24; h++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: Tooltip(
                  triggerMode: TooltipTriggerMode.tap,
                  message:
                      '${hourLabel(h)}: ${formatMinutes(window.hourMinutes[h])}',
                  child: Container(
                    height: maxMinutes == 0
                        ? 3
                        : math.max(
                            3.0,
                            maxHeight * window.hourMinutes[h] / maxMinutes,
                          ),
                    decoration: BoxDecoration(
                      color: window.containsHour(h)
                          ? const Color(0xFFFBBF24)
                          : const Color(0x40FFFFFF),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AxisLabel extends StatelessWidget {
  const _AxisLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(fontSize: 9.5, color: Color(0xFFCBD5E1)),
    );
  }
}
