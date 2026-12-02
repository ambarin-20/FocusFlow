import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/time_utils.dart';
import '../../../core/widgets/aurora_glass_card.dart';
import '../analytics_insights.dart';

const List<Color> _levelColors = [
  Color(0x1FFFFFFF),
  Color(0xFF2B6CB0),
  Color(0xFF3B8FD9),
  Color(0xFF38BDF8),
  Color(0xFFBAE6FD),
];

class StudyHeatmapCard extends StatelessWidget {
  const StudyHeatmapCard({
    super.key,
    required this.dayMinutes,
    required this.goalMinutes,
  });

  final Map<DateTime, int> dayMinutes;
  final int goalMinutes;

  @override
  Widget build(BuildContext context) {
    final today = startOfDay(DateTime.now());
    final start = heatmapStart(today);
    final summary = summarizeHeatmap(dayMinutes, from: start, to: today);
    final dayFmt = DateFormat('EEE, MMM d');
    final monthFmt = DateFormat('MMM');

    return AuroraGlassCard(
      accentColor: const Color(0xFF0284C7),
      secondaryColor: const Color(0xFF38BDF8),
      radius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Text(
                'STUDY HEATMAP',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: Color(0xFFCBD5E1),
                ),
              ),
              Spacer(),
              Text(
                'Last 16 weeks',
                style: TextStyle(fontSize: 11, color: Color(0xFFCBD5E1)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              const labelW = 22.0;
              const gap = 3.0;
              final avail = constraints.maxWidth - labelW;
              final cell = ((avail - gap * (heatmapWeeks - 1)) / heatmapWeeks)
                  .clamp(8.0, 20.0);
              final step = cell + gap;
              const dayLabels = ['M', '', 'W', '', 'F', '', 'S'];

              final monthLabels = <Widget>[];
              for (var col = 0; col < heatmapWeeks; col++) {
                final monday = addDays(start, col * 7);
                final prev = col == 0 ? null : addDays(start, (col - 1) * 7);
                final changed = prev == null || prev.month != monday.month;
                if (changed && (col == 0 || col >= 2)) {
                  monthLabels.add(
                    Positioned(
                      left: labelW + col * step,
                      child: Text(
                        monthFmt.format(monday),
                        style: const TextStyle(
                          fontSize: 10,
                          color: Color(0xFFCBD5E1),
                        ),
                      ),
                    ),
                  );
                }
              }

              final columns = <Widget>[];
              for (var col = 0; col < heatmapWeeks; col++) {
                final cells = <Widget>[];
                for (var row = 0; row < 7; row++) {
                  final date = addDays(start, col * 7 + row);
                  if (date.isAfter(today)) {
                    cells.add(SizedBox(width: cell, height: step));
                    continue;
                  }
                  final mins = dayMinutes[date] ?? 0;
                  final level = heatLevel(mins, goalMinutes);
                  final isToday = date == today;
                  cells.add(
                    Tooltip(
                      triggerMode: TooltipTriggerMode.tap,
                      message: mins == 0
                          ? '${dayFmt.format(date)}: no study'
                          : '${dayFmt.format(date)}: ${formatMinutes(mins)}',
                      child: Container(
                        width: cell,
                        height: cell,
                        margin: const EdgeInsets.only(bottom: gap),
                        decoration: BoxDecoration(
                          color: _levelColors[level],
                          borderRadius: BorderRadius.circular(3),
                          border: isToday
                              ? Border.all(color: Colors.white, width: 1.2)
                              : null,
                        ),
                      ),
                    ),
                  );
                }
                columns.add(
                  Padding(
                    padding: EdgeInsets.only(
                      right: col == heatmapWeeks - 1 ? 0 : gap,
                    ),
                    child: Column(children: cells),
                  ),
                );
              }

              return Column(
                children: [
                  SizedBox(height: 14, child: Stack(children: monthLabels)),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: labelW,
                        child: Column(
                          children: [
                            for (var r = 0; r < 7; r++)
                              SizedBox(
                                height: step,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    dayLabels[r],
                                    style: const TextStyle(
                                      fontSize: 9,
                                      color: Color(0xFFCBD5E1),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      ...columns,
                    ],
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text(
                'Less',
                style: TextStyle(fontSize: 10, color: Color(0xFFCBD5E1)),
              ),
              const SizedBox(width: 4),
              for (final c in _levelColors)
                Container(
                  width: 10,
                  height: 10,
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  decoration: BoxDecoration(
                    color: c,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              const SizedBox(width: 4),
              const Text(
                'Goal reached',
                style: TextStyle(fontSize: 10, color: Color(0xFFCBD5E1)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (summary.activeDays == 0)
            const Text(
              'Finish a focus session and your first square lights up.',
              style: TextStyle(fontSize: 12, color: Color(0xFFCBD5E1)),
            )
          else
            Row(
              children: [
                _Stat(
                  label: 'Active days',
                  value: '${summary.activeDays}/${summary.totalDays}',
                ),
                _Stat(
                  label: 'Longest streak',
                  value: '${summary.longestStreak}d',
                ),
                _Stat(
                  label: 'Best day',
                  value: formatMinutes(summary.bestDayMinutes),
                  sub: summary.bestDay == null
                      ? null
                      : DateFormat('MMM d').format(summary.bestDay!),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.sub});

  final String label;
  final String value;
  final String? sub;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
          Text(
            sub == null ? label : '$label \u2022 $sub',
            style: const TextStyle(fontSize: 10.5, color: Color(0xFFCBD5E1)),
          ),
        ],
      ),
    );
  }
}
