import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow/core/utils/time_utils.dart';

void main() {
  group('formatMinutes', () {
    test('formats minutes, hours and mixed values', () {
      expect(formatMinutes(0), '0m');
      expect(formatMinutes(45), '45m');
      expect(formatMinutes(60), '1h');
      expect(formatMinutes(135), '2h 15m');
    });
  });

  group('greetingFor', () {
    test('changes through the day', () {
      expect(greetingFor(DateTime(2026, 1, 1, 8)), 'Good morning');
      expect(greetingFor(DateTime(2026, 1, 1, 14)), 'Good afternoon');
      expect(greetingFor(DateTime(2026, 1, 1, 19)), 'Good evening');
      expect(greetingFor(DateTime(2026, 1, 1, 23)), 'Good night');
    });
  });

  group('addDays', () {
    test('moves across month boundaries', () {
      expect(addDays(DateTime(2026, 3, 1), -1), DateTime(2026, 2, 28));
      expect(addDays(DateTime(2026, 12, 31), 1), DateTime(2027, 1, 1));
    });
  });
}