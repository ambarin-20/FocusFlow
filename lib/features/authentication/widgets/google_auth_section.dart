import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/utils/snackbars.dart';
import '../../../core/widgets/hover_scale.dart';
import '../../../providers/auth_provider.dart';

/// "or" divider + "Continue with Google" button, used on Login and Register.
class GoogleAuthSection extends StatelessWidget {
  const GoogleAuthSection({super.key});

  Future<void> _signIn(BuildContext context) async {
    final auth = context.read<AuthProvider>();
    final success = await auth.signInWithGoogle();
    if (!success && context.mounted && auth.errorMessage != null) {
      showAppSnackBar(context, auth.errorMessage!, isError: true);
    }
    // On success the router redirects to Home automatically.
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBusy = context.select<AuthProvider, bool>((p) => p.isBusy);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Divider()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                'or',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const Expanded(child: Divider()),
          ],
        ),
        const SizedBox(height: 16),
        HoverScale(
          scale: 1.02,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              side: BorderSide(
                color: theme.colorScheme.primary.withValues(alpha: 0.45),
              ),
            ),
            onPressed: isBusy ? null : () => _signIn(context),
            icon: Text(
              'G',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: theme.colorScheme.primary,
              ),
            ),
            label: const Text('Continue with Google'),
          ),
        ),
      ],
    );
  }
}