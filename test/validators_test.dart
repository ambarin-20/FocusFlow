import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow/core/utils/validators.dart';

void main() {
  group('Validators.email', () {
    test('rejects empty and malformed emails', () {
      expect(Validators.email(''), isNotNull);
      expect(Validators.email('abc'), isNotNull);
      expect(Validators.email('a@b'), isNotNull);
    });

    test('accepts a valid email', () {
      expect(Validators.email('student@nsu.edu'), isNull);
    });
  });

  group('Validators.password', () {
    test('rejects empty password', () {
      expect(Validators.password(''), isNotNull);
    });

    test('rejects passwords that miss a rule', () {
      expect(Validators.password('Ab1!'), isNotNull); // too short
      expect(Validators.password('abcdefg1!'), isNotNull); // no uppercase
      expect(Validators.password('ABCDEFG1!'), isNotNull); // no lowercase
      expect(Validators.password('Abcdefgh!'), isNotNull); // no number
      expect(Validators.password('Abcdefg12'), isNotNull); // no special char
    });

    test('accepts a strong password', () {
      expect(Validators.password('Abcdef1!'), isNull);
    });
  });

  group('PasswordRules', () {
    test('checks each rule separately', () {
      expect(PasswordRules.hasMinLength('1234567'), isFalse);
      expect(PasswordRules.hasMinLength('12345678'), isTrue);
      expect(PasswordRules.hasUppercase('abc'), isFalse);
      expect(PasswordRules.hasUppercase('aBc'), isTrue);
      expect(PasswordRules.hasLowercase('ABC'), isFalse);
      expect(PasswordRules.hasLowercase('AbC'), isTrue);
      expect(PasswordRules.hasNumber('abc'), isFalse);
      expect(PasswordRules.hasNumber('ab1'), isTrue);
      expect(PasswordRules.hasSpecial('abc123'), isFalse);
      expect(PasswordRules.hasSpecial('abc@123'), isTrue);
    });
  });

  group('Validators.name', () {
    test('rejects empty and one-letter names', () {
      expect(Validators.name(''), isNotNull);
      expect(Validators.name('A'), isNotNull);
    });

    test('accepts a normal name', () {
      expect(Validators.name('Rahim Uddin'), isNull);
    });
  });

  group('Validators.confirmPassword', () {
    test('requires a match', () {
      expect(Validators.confirmPassword('abc', 'abcd'), isNotNull);
      expect(Validators.confirmPassword('abcd', 'abcd'), isNull);
    });
  });
}