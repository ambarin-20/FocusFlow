import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../features/reminders/reminder_items.dart';
import '../../models/study_circle_model.dart';
import '../../providers/exam_provider.dart';
import '../../providers/reminder_provider.dart';
import '../../providers/study_circle_provider.dart';
import '../../providers/task_provider.dart';
import '../routes/app_routes.dart';
import '../utils/reminder_seen.dart';

Future<void> showNotificationsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _NotificationsBottomSheet(),
  );
}

class _NotificationsBottomSheet extends StatefulWidget {
  const _NotificationsBottomSheet();

  @override
  State<_NotificationsBottomSheet> createState() =>
      _NotificationsBottomSheetState();
}

class _NotificationsBottomSheetState extends State<_NotificationsBottomSheet> {
  @override
  void initState() {
    super.initState();
    // Opening the bell clears the badge. Items stay blue until opened.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<StudyCircleProvider>().markAllNotificationsSeen();

      final reminders = context.read<ReminderProvider>().reminders;
      final tasks = context.read<TaskProvider>().tasks;
      final exams = context.read<ExamProvider>().exams;
      final urgent = urgentReminderCount(
        reminders: reminders,
        tasks: tasks,
        exams: exams,
        now: DateTime.now(),
      );
      ReminderSeen.markSeen(urgent);
    });
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inSeconds < 60) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  IconData _iconForKind(String kind) {
    switch (kind) {
      case 'solution':
        return Icons.lightbulb_rounded;
      case 'join':
        return Icons.person_add_alt_1_rounded;
      default:
        return Icons.forum_rounded;
    }
  }

  Color _colorForKind(String kind) {
    switch (kind) {
      case 'solution':
        return const Color(0xFF16A34A);
      case 'join':
        return const Color(0xFF7C3AED);
      default:
        return const Color(0xFF2563EB);
    }
  }

  @override
  Widget build(BuildContext context) {
    final circleProvider = context.watch<StudyCircleProvider>();
    final items = circleProvider.myCircleNotifications;
    final unreadItems =
        items.where((a) => circleProvider.isActivityUnread(a.id)).length;
    final reminders = context.watch<ReminderProvider>().reminders;
    final tasks = context.watch<TaskProvider>().tasks;
    final exams = context.watch<ExamProvider>().exams;
    final urgent = urgentReminderCount(
      reminders: reminders,
      tasks: tasks,
      exams: exams,
      now: DateTime.now(),
    );

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.78,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 16, 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0ECFF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.notifications_active_rounded,
                      color: Color(0xFF1D3E5E),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notifications',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        Text(
                          'Study Circle updates & alerts',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      context.go(AppRoutes.reminders);
                    },
                    icon: const Icon(Icons.alarm_rounded, size: 16),
                    label: Text(
                      urgent > 0 ? 'Reminders ($urgent)' : 'Reminders',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            if (unreadItems > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 12, 0),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: circleProvider.markAllNotificationsRead,
                    icon: const Icon(Icons.done_all_rounded, size: 16),
                    label: Text(
                      'Mark all as read ($unreadItems)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 34, 24, 38),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: Color(0xFFF1F5F9),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.notifications_none_rounded,
                        size: 30,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'No Study Circle notifications yet',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'When someone posts a message, file, or solution in your Study Circles, it will appear right here.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              )
            else
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final CircleActivityModel item = items[index];
                    final isNew = circleProvider.isActivityUnread(item.id);
                    final accent = _colorForKind(item.kind);

                    return InkWell(
                      onTap: () {
                        context
                            .read<StudyCircleProvider>()
                            .markNotificationRead(item.id);
                        Navigator.of(context).pop();
                        context.go('${AppRoutes.studyCircles}/${item.circleId}');
                      },
                      borderRadius: BorderRadius.circular(16),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isNew
                              ? const Color(0xFFE3EEFF)
                              : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isNew
                                ? const Color(0xFF93C5FD)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: accent.withValues(
                                  alpha: isNew ? 0.16 : 0.08,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _iconForKind(item.kind),
                                color: isNew ? accent : const Color(0xFF94A3B8),
                                size: 19,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          item.circleName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w800,
                                            color: isNew
                                                ? const Color(0xFF2563EB)
                                                : const Color(0xFF94A3B8),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _timeAgo(item.createdAt),
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: isNew
                                              ? FontWeight.w700
                                              : FontWeight.w400,
                                          color: isNew
                                              ? const Color(0xFF2563EB)
                                              : const Color(0xFF94A3B8),
                                        ),
                                      ),
                                      if (isNew) ...[
                                        const SizedBox(width: 6),
                                        Container(
                                          width: 9,
                                          height: 9,
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF2563EB),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    item.summary,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: isNew
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: isNew
                                          ? const Color(0xFF0F172A)
                                          : const Color(0xFF64748B),
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: Color(0xFF94A3B8),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}
