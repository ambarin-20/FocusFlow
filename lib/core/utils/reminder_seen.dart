import 'package:flutter/foundation.dart';

/// Remembers how many urgent reminders the user has already looked at,
/// so the bell badge only shows new ones. The value is saved by
/// StudyCircleProvider (through [persist]) so a refresh keeps it.
class ReminderSeen {
  ReminderSeen._();

  static const int _notLoaded = 1 << 30;

  static final ValueNotifier<int> seenCount = ValueNotifier<int>(_notLoaded);
  static bool _loaded = false;

  /// Set by the app to save the value.
  static void Function(int value)? persist;

  /// Called when the signed-in user changes.
  static void reset() {
    _loaded = false;
    Future.microtask(() => seenCount.value = _notLoaded);
  }

  /// Called when the saved value arrives.
  static void restore(int value) {
    _loaded = true;
    if (seenCount.value != value) seenCount.value = value;
  }

  /// Called while the Reminders page is open: everything is now seen.
  static void markSeen(int urgent) {
    if (!_loaded) return;
    if (seenCount.value != urgent) {
      seenCount.value = urgent;
      persist?.call(urgent);
    }
  }

  /// If urgent items dropped below the seen mark (done or snoozed),
  /// lower the mark so later new ones show up again.
  static void clamp(int urgent) {
    if (!_loaded) return;
    if (urgent < seenCount.value) {
      seenCount.value = urgent;
      persist?.call(urgent);
    }
  }
}
