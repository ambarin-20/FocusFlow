import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/utils/snackbars.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_text_field.dart';
import '../../core/widgets/fade_slide_in.dart';
import '../../core/widgets/hover_highlight.dart';
import '../../core/widgets/password_requirements.dart';
import '../../providers/auth_provider.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _changePassword(BuildContext context) async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => const _ChangePasswordDialog(),
    );
    if (changed == true && context.mounted) {
      showAppSnackBar(context, 'Password changed successfully');
    }
  }

  Future<void> _deactivateAccount(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Deactivate account?'),
        content: const Text(
          'You will be signed out. Your subjects, tasks, notes and study '
          'history are kept and nothing is deleted. Sign in again any time '
          'to reactivate your account.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final ok = await auth.deactivateAccount();
    if (!context.mounted) return;
    if (!ok) {
      showAppSnackBar(
        context,
        auth.errorMessage ?? 'Could not deactivate your account. Please try again.',
      );
    }
    // On success the user is signed out and the router opens Login.
  }

  Future<void> _deleteAccount(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    // On success the account is gone and the router opens Login.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final auth = context.watch<AuthProvider>();
    final hasPassword = auth.hasPasswordProvider;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FadeSlideIn(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(
              'Account',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        FadeSlideIn(
          delay: const Duration(milliseconds: 80),
          child: AppCard(
            padding: EdgeInsets.zero,
            interactive: false,
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: HoverHighlightGroup(
                  radius: 12,
                  color: theme.colorScheme.primary.withValues(alpha: 0.10),
                  child: Column(
                    children: [
                      HoverHighlightItem(
                        child: ListTile(
                          hoverColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: const Icon(Icons.email_outlined),
                          title: const Text('Email'),
                          subtitle: Text(auth.email),
                        ),
                      ),
                      HoverHighlightItem(
                        child: ListTile(
                          hoverColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: const Icon(Icons.login),
                          title: const Text('Sign-in method'),
                          subtitle: Text(auth.signInMethodLabel),
                        ),
                      ),
                      HoverHighlightItem(
                        child: ListTile(
                          hoverColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          leading: const Icon(Icons.lock_outline),
                          title: const Text('Change password'),
                          subtitle: hasPassword
                              ? null
                              : const Text(
                            'Not available. You signed in with Google.',
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          enabled: hasPassword,
                          onTap: hasPassword
                              ? () => _changePassword(context)
                              : null,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 24),
        FadeSlideIn(
          delay: const Duration(milliseconds: 160),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(
              'Danger zone',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.error,
              ),
            ),
          ),
        ),
        FadeSlideIn(
          delay: const Duration(milliseconds: 200),
          child: AppCard(
            onTap: () => _deactivateAccount(context),
            child: Row(
              children: [
                Icon(
                  Icons.pause_circle_outline_rounded,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Deactivate account',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Signs you out and pauses your account. Your data is kept. Sign in again to reactivate.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          delay: const Duration(milliseconds: 240),
          child: AppCard(
            onTap: () => _deleteAccount(context),
            child: Row(
              children: [
                Icon(
                  Icons.delete_forever_outlined,
                  color: theme.colorScheme.error,
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Delete account',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Permanently deletes your account and all your study data.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Change password dialog
// -----------------------------------------------------------------------------

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    final success = await auth.changePassword(
      currentPassword: _currentController.text,
      newPassword: _newController.text,
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = auth.errorMessage ?? 'Could not change the password.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Change password'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _currentController,
                  label: 'Current password',
                  icon: Icons.lock_outline,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  validator: Validators.loginPassword,
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _newController,
                  label: 'New password',
                  icon: Icons.lock_reset,
                  isPassword: true,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    final base = Validators.password(value);
                    if (base != null) return base;
                    if (value == _currentController.text) {
                      return 'New password must be different';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _newController,
                  builder: (context, value, _) =>
                      PasswordRequirements(password: value.text),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _confirmController,
                  label: 'Confirm new password',
                  icon: Icons.lock_reset,
                  isPassword: true,
                  textInputAction: TextInputAction.done,
                  validator: (value) =>
                      Validators.confirmPassword(value, _newController.text),
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Text('Change password'),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Delete account dialog
// -----------------------------------------------------------------------------

class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _formKey = GlobalKey<FormState>();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _submit(bool hasPassword) async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = context.read<AuthProvider>();
    final success = await auth.deleteAccount(
      password: hasPassword ? _passwordController.text : null,
    );
    if (!mounted) return;
    if (success) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = auth.errorMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasPassword = context.read<AuthProvider>().hasPasswordProvider;

    return AlertDialog(
      title: const Text('Delete account?'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'This permanently deletes your account, subjects, tasks, '
                      'notes and all study history. This cannot be undone.',
                ),
                const SizedBox(height: 16),
                if (hasPassword) ...[
                  AppTextField(
                    controller: _passwordController,
                    label: 'Current password',
                    icon: Icons.lock_outline,
                    isPassword: true,
                    textInputAction: TextInputAction.next,
                    validator: Validators.loginPassword,
                  ),
                  const SizedBox(height: 16),
                ] else ...[
                  const Text(
                    'You will be asked to sign in with Google again to confirm.',
                  ),
                  const SizedBox(height: 16),
                ],
                AppTextField(
                  controller: _confirmController,
                  label: 'Type DELETE to confirm',
                  icon: Icons.warning_amber_rounded,
                  textInputAction: TextInputAction.done,
                  validator: (value) => value?.trim() == 'DELETE'
                      ? null
                      : 'Type DELETE in capital letters',
                  onSubmitted: (_) => _submit(hasPassword),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: TextStyle(color: theme.colorScheme.error),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _busy ? null : () => _submit(hasPassword),
          child: _busy
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
              : const Text('Delete forever'),
        ),
      ],
    );
  }
}