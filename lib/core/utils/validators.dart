class PasswordRules {
  PasswordRules._();

  static const int minLength = 8;

  static final RegExp _upper = RegExp(r'[A-Z]');
  static final RegExp _lower = RegExp(r'[a-z]');
  static final RegExp _digit = RegExp(r'[0-9]');
  static final RegExp _special = RegExp(r'[^A-Za-z0-9\s]');

  static bool hasMinLength(String v) => v.length >= minLength;
  static bool hasUppercase(String v) => _upper.hasMatch(v);
  static bool hasLowercase(String v) => _lower.hasMatch(v);
  static bool hasNumber(String v) => _digit.hasMatch(v);
  static bool hasSpecial(String v) => _special.hasMatch(v);

  static bool isStrong(String v) =>
      hasMinLength(v) &&
          hasUppercase(v) &&
          hasLowercase(v) &&
          hasNumber(v) &&
          hasSpecial(v);
}

class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? name(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Name is required';
    if (v.length < 2) return 'Name is too short';
    if (v.length > 60) return 'Name must be 60 characters or less';
    return null;
  }

  static String? email(String? value) {
    final v = value?.trim() ?? '';
    if (v.isEmpty) return 'Email is required';
    if (!_emailRegex.hasMatch(v)) return 'Enter a valid email address';
    return null;
  }

  /// For registration: all strength rules must pass.
  static String? password(String? value) {
    final v = value ?? '';
    if (v.isEmpty) return 'Password is required';
    if (!PasswordRules.isStrong(v)) {
      return 'Password does not meet all the requirements';
    }
    return null;
  }

  /// For login: only checks that something was entered.
  static String? loginPassword(String? value) {
    if (value == null || value.isEmpty) return 'Password is required';
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) return 'Please confirm your password';
    if (value != original) return 'Passwords do not match';
    return null;
  }
}