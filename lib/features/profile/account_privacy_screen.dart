import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/snackbars.dart';
import '../../providers/auth_provider.dart';

class AccountPrivacyScreen extends StatefulWidget {
  const AccountPrivacyScreen({super.key});

  @override
  State<AccountPrivacyScreen> createState() => _AccountPrivacyScreenState();
}

class _AccountPrivacyScreenState extends State<AccountPrivacyScreen> {
  String _visibility = 'Public';
  bool _showStudyActivity = true;
  bool _showPointsAndBadges = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = context.read<AuthProvider>().profile;
    if (p != null) {
      _visibility = p.profileVisibility;
      _showStudyActivity = p.showStudyActivity;
      _showPointsAndBadges = p.showPointsAndBadges;
    }
  }

  Future<void> _openChangePasswordDialog() async {
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Current Password',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'New Password (min 8 chars)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final success = await context.read<AuthProvider>().changePassword(
                    currentPassword: currentCtrl.text,
                    newPassword: newCtrl.text,
                  );
              if (ctx.mounted) Navigator.pop(ctx, success);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    currentCtrl.dispose();
    newCtrl.dispose();
    if (!mounted) return;
    if (ok == true) {
      showAppSnackBar(context, 'Password changed successfully!');
    } else if (ok == false) {
      showAppSnackBar(
        context,
        context.read<AuthProvider>().errorMessage ??
            'Could not change password.',
        isError: true,
      );
    }
  }

  Future<void> _openDeleteAccountDialog() async {
    final passCtrl = TextEditingController();
    final hasPassword = context.read<AuthProvider>().hasPasswordProvider;
    String? deleteError;

    final deleted = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This will permanently delete all your tasks, notes, study circles and progress.',
            ),
            if (hasPassword) ...[
              const SizedBox(height: 12),
              TextField(
                controller: passCtrl,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm Password',
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () async {
              final auth = context.read<AuthProvider>();
              final ok = await auth.deleteAccount(
                password: hasPassword ? passCtrl.text : null,
              );
              if (!ctx.mounted) return;
              if (ok) {
                Navigator.pop(ctx, true);
              } else {
                deleteError = auth.errorMessage ?? 'Could not delete account.';
                Navigator.pop(ctx, false);
              }
            },
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );
    passCtrl.dispose();
    if (!mounted) return;
    if (deleted == false && deleteError != null) {
      showAppSnackBar(context, deleteError!, isError: true);
    }
  }

  Future<void> _savePrivacy() async {
    setState(() => _saving = true);
    final auth = context.read<AuthProvider>();
    final ok = await auth.updateProfileFields({
      'profileVisibility': _visibility,
      'showStudyActivity': _showStudyActivity,
      'showPointsAndBadges': _showPointsAndBadges,
    });
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) {
      showAppSnackBar(context, 'Privacy settings updated!');
      Navigator.of(context).pop();
    } else {
      showAppSnackBar(
        context,
        auth.errorMessage ?? 'Could not save privacy settings.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final isDark = theme.brightness == Brightness.dark;

    Widget card(Widget child) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark ? theme.colorScheme.surface : Colors.white,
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

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Account & Privacy',
          style: TextStyle(fontWeight: FontWeight.w900),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
        children: [
          card(
            Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDBEAFE),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.email_outlined,
                      color: Color(0xFF2563EB),
                    ),
                  ),
                  title: const Text(
                    'Change Email',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: Text(auth.email),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {
                    showAppSnackBar(
                      context,
                      'Signed in with ${auth.email} (${auth.signInMethodLabel})',
                    );
                  },
                ),
                const Divider(height: 8),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE0E7FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.lock_outline_rounded,
                      color: Color(0xFF4F46E5),
                    ),
                  ),
                  title: const Text(
                    'Change Password',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                  subtitle: const Text('Keep your account secure'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: auth.hasPasswordProvider
                      ? _openChangePasswordDialog
                      : () => showAppSnackBar(
                            context,
                            'Password is managed via Google Sign-In.',
                          ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const Row(
            children: [
              Icon(Icons.shield_rounded, size: 18, color: Color(0xFF2563EB)),
              SizedBox(width: 6),
              Text(
                'Privacy Settings',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          card(
            Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Profile Visibility',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    DropdownButton<String>(
                      value: _visibility,
                      underline: const SizedBox.shrink(),
                      items: const ['Public', 'Circle Members', 'Private']
                          .map(
                            (v) => DropdownMenuItem(
                              value: v,
                              child: Text(
                                v,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _visibility = v);
                      },
                    ),
                  ],
                ),
                const Divider(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Show Study Activity',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  value: _showStudyActivity,
                  onChanged: (v) => setState(() => _showStudyActivity = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Show Points & Badges',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  value: _showPointsAndBadges,
                  onChanged: (v) => setState(() => _showPointsAndBadges = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          const Row(
            children: [
              Icon(
                Icons.manage_accounts_rounded,
                size: 18,
                color: Color(0xFF475569),
              ),
              SizedBox(width: 6),
              Text(
                'Account Management',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
              ),
            ],
          ),
          const SizedBox(height: 8),
          card(
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.delete_outline_rounded,
                  color: Color(0xFFDC2626),
                ),
              ),
              title: const Text(
                'Delete Account',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFDC2626),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _openDeleteAccountDialog,
            ),
          ),
          const SizedBox(height: 20),

          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _saving ? null : _savePrivacy,
              icon: const Icon(Icons.check_rounded),
              label: Text(
                _saving ? 'Saving...' : 'Save Changes',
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
