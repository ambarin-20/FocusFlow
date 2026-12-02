import 'package:flutter/material.dart';

void showAppSnackBar(
    BuildContext context,
    String message, {
      bool isError = false,
    }) {
  final scheme = Theme.of(context).colorScheme;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: TextStyle(color: isError ? scheme.onError : null),
        ),
        backgroundColor: isError ? scheme.error : null,
      ),
    );
}