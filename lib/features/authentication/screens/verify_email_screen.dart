import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/loading_button.dart';
import '../../../providers/auth_provider.dart';
import '../widgets/auth_scaffold.dart';

class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key});

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  static const int _resendCooldownSeconds = 60;

  Timer? _pollTimer;
  Timer? _cooldownTimer;
  int _cooldown = 0;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    // Automatically detect when the user has clicked the link.
    _pollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      context.read<AuthProvider>().checkEmailVerified();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _cooldownTimer?.cancel();
    super.dispose();
  }

  void _startCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _cooldown = _resendCooldownSeconds);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      setState(() => _cooldown--);
      if (_cooldown <= 0) timer.cancel();
    });
  }

  Future<void> _resend() async {
    final auth = context.read<AuthProvider>();
    final success = await auth.resendVerificationEmail();
    if (!mounted) return;
    if (success) {
      showAppSnackBar(
        context,
        'Verification email sent. Check your inbox and spam folder.',
      );
      _startCooldown();
    } else {
      showAppSnackBar(
        context,
        auth.errorMessage ?? 'Could not send the email. Please try again.',
        isError: true,
      );
    }
  }

  Future<void> _checkNow() async {
    final auth = context.read<AuthProvider>();
    setState(() => _checking = true);
    final verified = await auth.checkEmailVerified(showErrors: true);
    if (!mounted) return;
    setState(() => _checking = false);
    if (!verified) {
      showAppSnackBar(
        context,
        auth.errorMessage ??
            'Your email is not verified yet. Please click the link in the email first.',
        isError: true,
      );
    }
    // If verified, the router moves to Home automatically.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final email = context.select<AuthProvider, String>((p) => p.email);
    final isBusy = context.select<AuthProvider, bool>((p) => p.isBusy);

    return AuthScaffold(
      title: 'Verify your email',
      subtitle: 'One last step before you start studying',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.mark_email_unread_outlined,
            size: 56,
            color: theme.colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(text: 'We sent a verification link to '),
                TextSpan(
                  text: email,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const TextSpan(
                  text: '. Open the email and click the link, then come back '
                      'here. Check your spam folder if you cannot find it.',
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          LoadingButton(
            label: 'I have verified my email',
            isLoading: _checking,
            onPressed: _checkNow,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: (isBusy || _cooldown > 0) ? null : _resend,
            child: Text(
              _cooldown > 0
                  ? 'Resend email in ${_cooldown}s'
                  : 'Resend verification email',
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: isBusy
                ? null
                : () => context.read<AuthProvider>().discardUnverifiedAccount(),
            child: const Text('Wrong email? Register again'),
          ),
        ],
      ),
    );
  }
}