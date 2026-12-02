import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/snackbars.dart';
import '../../providers/auth_provider.dart';

class ThemeSettingsScreen extends StatefulWidget {
  const ThemeSettingsScreen({super.key});

  @override
  State<ThemeSettingsScreen> createState() => _ThemeSettingsScreenState();
}

class _ThemeSettingsScreenState extends State<ThemeSettingsScreen> {
  String _selected = 'blue';
  bool _saving = false;

  static const _themes = <({
    String id,
    String label,
    Color primary,
    Color secondary,
    Color bg,
  })>[
    (
      id: 'blue',
      label: 'Blue (Default)',
      primary: Color(0xFF2563EB),
      secondary: Color(0xFF60A5FA),
      bg: Color(0xFFDBEAFE),
    ),
    (
      id: 'purple',
      label: 'Purple',
      primary: Color(0xFF9333EA),
      secondary: Color(0xFFC084FC),
      bg: Color(0xFFF3E8FF),
    ),
    (
      id: 'green',
      label: 'Green',
      primary: Color(0xFF16A34A),
      secondary: Color(0xFF4ADE80),
      bg: Color(0xFFDCFCE7),
    ),
    (
      id: 'orange',
      label: 'Orange',
      primary: Color(0xFFEA580C),
      secondary: Color(0xFFFB923C),
      bg: Color(0xFFFFEDD5),
    ),
    (
      id: 'pink',
      label: 'Pink',
      primary: Color(0xFFDB2777),
      secondary: Color(0xFFF472B6),
      bg: Color(0xFFFCE7F3),
    ),
    (
      id: 'custom',
      label: 'Custom',
      primary: Color(0xFF0D9488),
      secondary: Color(0xFF2DD4BF),
      bg: Color(0xFFCCFBF1),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _selected = context.read<AuthProvider>().profile?.accentTheme ?? 'blue';
  }

  Future<void> _apply() async {
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfileFields({'accentTheme': _selected});
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      showAppSnackBar(context, 'Theme applied!');
      Navigator.of(context).pop();
    } else {
      showAppSnackBar(
        context,
        auth.errorMessage ?? 'Could not apply theme.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Theme Settings',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        children: [
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFFDBEAFE), Color(0xFFF3E8FF)],
                ),
              ),
              child: const Icon(
                Icons.palette_rounded,
                size: 46,
                color: Color(0xFF2563EB),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Choose Your Theme',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          const Text(
            'Make FocusFlow feel like you!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
          ),
          const SizedBox(height: 20),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _themes.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.92,
            ),
            itemBuilder: (context, index) {
              final item = _themes[index];
              final isSelected = _selected == item.id;
              return GestureDetector(
                onTap: () => setState(() => _selected = item.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Theme.of(context).colorScheme.surface
                        : item.bg.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isSelected ? item.primary : Colors.transparent,
                      width: 2.2,
                    ),
                  ),
                  child: Stack(
                    children: [
                      if (isSelected)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: CircleAvatar(
                            radius: 10,
                            backgroundColor: item.primary,
                            child: const Icon(
                              Icons.check,
                              size: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [item.primary, item.secondary],
                                ),
                              ),
                              child: item.id == 'custom'
                                  ? const Icon(
                                      Icons.auto_awesome_rounded,
                                      color: Colors.white,
                                      size: 20,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),

          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _saving ? null : _apply,
              icon: const Icon(Icons.check_rounded),
              label: Text(
                _saving ? 'Applying...' : 'Apply Theme',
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
