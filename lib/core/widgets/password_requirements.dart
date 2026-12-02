import 'package:flutter/material.dart';

import '../utils/validators.dart';

class PasswordRequirements extends StatelessWidget {
  const PasswordRequirements({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    final items = <(String, bool)>[
      ('At least 8 characters', PasswordRules.hasMinLength(password)),
      ('1 uppercase letter (A-Z)', PasswordRules.hasUppercase(password)),
      ('1 lowercase letter (a-z)', PasswordRules.hasLowercase(password)),
      ('1 number (0-9)', PasswordRules.hasNumber(password)),
      ('1 special character (!@#\$%...)', PasswordRules.hasSpecial(password)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final item in items)
          _RequirementRow(label: item.$1, met: item.$2),
      ],
    );
  }
}

class _RequirementRow extends StatelessWidget {
  const _RequirementRow({required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color =
    met ? Colors.green.shade600 : theme.colorScheme.onSurfaceVariant;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Icon(
            met ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 18,
            color: color,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: color),
          ),
        ],
      ),
    );
  }
}