import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/snackbars.dart';
import '../../providers/auth_provider.dart';
import 'theme_settings_screen.dart';

class StudyPreferencesScreen extends StatefulWidget {
  const StudyPreferencesScreen({super.key});

  @override
  State<StudyPreferencesScreen> createState() => _StudyPreferencesScreenState();
}

class _StudyPreferencesScreenState extends State<StudyPreferencesScreen> {
  double _dailyHours = 4;
  int _focusMinutes = 25;
  int _breakMinutes = 5;
  bool _remindersEnabled = true;
  String _reminderTime = '20:00';
  String _themeMode = 'light';
  String _accentTheme = 'blue';
  bool _saving = false;
  String _studyStart = '18:00';
  String _studyEnd = '22:00';

  static const _focusOptions = [15, 25, 30, 45, 50, 60];
  static const _breakOptions = [5, 10, 15, 20];
  static const _swatches = <({String id, Color color})>[
    (id: 'blue', color: Color(0xFF2563EB)),
    (id: 'indigo', color: Color(0xFF6366F1)),
    (id: 'purple', color: Color(0xFF9333EA)),
    (id: 'pink', color: Color(0xFFEC4899)),
    (id: 'orange', color: Color(0xFFF97316)),
  ];

  @override
  void initState() {
    super.initState();
    final p = context.read<AuthProvider>().profile;
    if (p != null) {
      _dailyHours = (p.dailyStudyGoal / 60).clamp(1, 12).roundToDouble();
      _focusMinutes = _focusOptions.contains(p.pomodoroFocusMinutes)
          ? p.pomodoroFocusMinutes
          : 25;
      _breakMinutes = _breakOptions.contains(p.pomodoroBreakMinutes)
          ? p.pomodoroBreakMinutes
          : 5;
      _remindersEnabled = p.remindersEnabled;
      _reminderTime = p.reminderTime;
      _studyStart = p.preferredStudyStart;
      _studyEnd = p.preferredStudyEnd;
      _themeMode = p.themeMode;
      _accentTheme = p.accentTheme;
    }
  }

  String _formatReminderTime(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return '8:00 PM';
    final h = int.tryParse(parts[0]) ?? 20;
    final m = int.tryParse(parts[1]) ?? 0;
    final dt = DateTime(2026, 1, 1, h, m);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final ampm = dt.hour >= 12 ? 'PM' : 'AM';
    final minStr = dt.minute.toString().padLeft(2, '0');
    return '$hour12:$minStr $ampm';
  }

  Future<void> _pickReminderTime() async {
    final parts = _reminderTime.split(':');
    final initial = TimeOfDay(
      hour: int.tryParse(parts.first) ?? 20,
      minute: parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null) return;
    setState(() {
      _reminderTime =
          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    });
  }

  int _minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.first) ?? 0;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return h * 60 + m;
  }

  Future<void> _pickStudyTime(bool isStart) async {
    final minutes = _minutesOf(isStart ? _studyStart : _studyEnd);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: (minutes ~/ 60) % 24, minute: minutes % 60),
    );
    if (picked == null) return;
    final value =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() {
      if (isStart) {
        _studyStart = value;
      } else {
        _studyEnd = value;
      }
    });
  }

  Future<void> _save() async {
    if (_minutesOf(_studyEnd) - _minutesOf(_studyStart) < 60) {
      showAppSnackBar(
        context,
        'Study window must end at least 1 hour after it starts.',
        isError: true,
      );
      return;
    }
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfileFields({
      'dailyStudyGoal': (_dailyHours.round() * 60).clamp(30, 1440),
      'pomodoroFocusMinutes': _focusMinutes,
      'pomodoroBreakMinutes': _breakMinutes,
      'remindersEnabled': _remindersEnabled,
      'reminderTime': _reminderTime,
      'preferredStudyStart': _studyStart,
      'preferredStudyEnd': _studyEnd,
      'themeMode': _themeMode,
      'accentTheme': _accentTheme,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      showAppSnackBar(context, 'Study preferences saved!');
      Navigator.of(context).pop();
    } else {
      showAppSnackBar(
        context,
        auth.errorMessage ?? 'Could not save preferences.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Study Preferences',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          // 1. Daily Study Goal
          _PrefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.track_changes_rounded,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Daily Study Goal',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    Text(
                      '${_dailyHours.round()} hours',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'How many hours do you want to study daily?',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                Slider(
                  value: _dailyHours,
                  min: 1,
                  max: 12,
                  divisions: 11,
                  label: '${_dailyHours.round()}h',
                  onChanged: (v) => setState(() => _dailyHours = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Study window (used by the Smart Planner)
          _PrefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      color: Color(0xFF2563EB),
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Study Window',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'The Smart Planner only schedules study blocks between these times.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickStudyTime(true),
                        icon: const Icon(Icons.wb_twilight_rounded, size: 18),
                        label: Text('From ${_formatReminderTime(_studyStart)}'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _pickStudyTime(false),
                        icon: const Icon(Icons.nights_stay_rounded, size: 18),
                        label: Text('To ${_formatReminderTime(_studyEnd)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 2. Pomodoro Settings
          _PrefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.timer_outlined,
                      color: Color(0xFFEF4444),
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Pomodoro Settings',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Focus Duration',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    DropdownButton<int>(
                      value: _focusMinutes,
                      underline: const SizedBox.shrink(),
                      items: _focusOptions
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                '$m min',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _focusMinutes = v);
                      },
                    ),
                  ],
                ),
                const Divider(height: 14),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Break Duration',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    DropdownButton<int>(
                      value: _breakMinutes,
                      underline: const SizedBox.shrink(),
                      items: _breakOptions
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                '$m min',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _breakMinutes = v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 3. Reminder Preferences
          _PrefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.notifications_active_rounded,
                      color: Color(0xFFF59E0B),
                      size: 20,
                    ),
                    SizedBox(width: 8),
                    Text(
                      'Reminder Preferences',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Get reminders for your tasks and study goals.',
                  style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Enable Reminders',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  value: _remindersEnabled,
                  onChanged: (v) => setState(() => _remindersEnabled = v),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.access_time_rounded, size: 20),
                  title: const Text(
                    'Reminder Time',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  trailing: TextButton(
                    onPressed: _remindersEnabled ? _pickReminderTime : null,
                    child: Text(
                      _formatReminderTime(_reminderTime),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // 4. Appearance
          _PrefCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.palette_rounded,
                      color: Color(0xFF9333EA),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Appearance',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ThemeSettingsScreen(),
                        ),
                      ),
                      child: const Text('More Themes'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    _ThemeModeChip(
                      icon: Icons.wb_sunny_rounded,
                      label: 'Light',
                      selected: _themeMode == 'light',
                      onTap: () => setState(() => _themeMode = 'light'),
                    ),
                    const SizedBox(width: 8),
                    _ThemeModeChip(
                      icon: Icons.nightlight_round,
                      label: 'Dark',
                      selected: _themeMode == 'dark',
                      onTap: () => setState(() => _themeMode = 'dark'),
                    ),
                    const SizedBox(width: 8),
                    _ThemeModeChip(
                      icon: Icons.brightness_auto_rounded,
                      label: 'Auto',
                      selected: _themeMode == 'system',
                      onTap: () => setState(() => _themeMode = 'system'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: _swatches.map((s) {
                    final active = _accentTheme == s.id;
                    return GestureDetector(
                      onTap: () => setState(() => _accentTheme = s.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: s.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: active
                                ? (isDark ? Colors.white : Colors.black87)
                                : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: active
                            ? const Icon(
                                Icons.check,
                                color: Colors.white,
                                size: 17,
                              )
                            : null,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.check_rounded),
              label: Text(
                _saving ? 'Saving...' : 'Save Preferences',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PrefCard extends StatelessWidget {
  const _PrefCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? Theme.of(context).colorScheme.surface : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _ThemeModeChip extends StatelessWidget {
  const _ThemeModeChip({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected
                ? primary.withValues(alpha: 0.14)
                : Colors.grey.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(icon, size: 19, color: selected ? primary : null),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: selected ? primary : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
