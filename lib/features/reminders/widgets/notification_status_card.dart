import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/app_card.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/notification_service.dart';

class NotificationStatusCard extends StatefulWidget {
  const NotificationStatusCard({super.key});

  @override
  State<NotificationStatusCard> createState() => _NotificationStatusCardState();
}

class _NotificationStatusCardState extends State<NotificationStatusCard>
    with WidgetsBindingObserver {
  final NotificationService _service = NotificationService.instance;
  bool? _enabled;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    if (!_service.isSupported) return;
    await _service.init();
    final enabled = await _service.isEnabled();
    if (mounted) setState(() => _enabled = enabled);
  }

  Future<void> _allow() async {
    setState(() => _busy = true);
    await _service.requestPermission();
    await _refresh();
    if (!mounted) return;
    setState(() => _busy = false);
    if (_enabled != true) {
      showAppSnackBar(
        context,
        'Allow notifications for FocusFlow in your phone settings.',
        isError: true,
      );
    }
  }

  String _timeLabel(String hhmm) {
    final parts = hhmm.split(':');
    final hour = int.tryParse(parts.first);
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : null;
    if (hour == null || minute == null) return hhmm;
    return TimeOfDay(hour: hour, minute: minute).format(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profile = context.watch<AuthProvider>().profile;

    final IconData icon;
    final String title;
    final String subtitle;
    Widget? action;

    if (!_service.isSupported) {
      icon = Icons.info_outline_rounded;
      title = 'Phone notifications work in the Android app';
      subtitle = 'On the web, your reminders show here and on the bell icon.';
    } else if (_enabled == null) {
      return const SizedBox.shrink();
    } else if (_enabled == false) {
      icon = Icons.notifications_off_outlined;
      title = 'Notifications are off';
      subtitle = 'Allow them to get reminders when the app is closed.';
      action = FilledButton(
        onPressed: _busy ? null : _allow,
        child: const Text('Allow'),
      );
    } else {
      icon = Icons.notifications_active_rounded;
      title = 'Notifications are on';
      subtitle = (profile?.remindersEnabled ?? false)
          ? 'Daily study reminder at ${_timeLabel(profile!.reminderTime)}'
          : 'Daily study reminder is off (change it in Study Preferences)';
    }

    return AppCard(
      interactive: false,
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(icon, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(subtitle, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 8), action],
        ],
      ),
    );
  }
}