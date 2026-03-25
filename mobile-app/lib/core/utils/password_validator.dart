/// Password validation utility
///
/// Enforces strict password requirements:
/// - Minimum 8 characters
/// - At least 1 uppercase letter (A-Z)
/// - At least 1 lowercase letter (a-z)
/// - At least 1 number (0-9)
/// - At least 1 special character (!@#$%^&*)
///
/// WHY THESE RULES?
/// - 8 characters: Prevents weak, short passwords
/// - Uppercase: Increases character set complexity
/// - Lowercase: Adds diversity
/// - Number: Prevents pure-letter passwords
/// - Special char: Forces dictionary attack to be much harder
///
/// These match FastAPI backend validation in schemas.py
class PasswordValidator {
  /// Validates password strength
  ///
  /// Returns error message if invalid, or null if valid
  static String? validate(String? password) {
    if (password == null || password.isEmpty) {
      return 'Password is required';
    }

    if (password.length < 8) {
      return 'Password must be at least 8 characters';
    }

    // Check for at least one uppercase letter
    if (!password.contains(RegExp(r'[A-Z]'))) {
      return 'Password must contain at least one uppercase letter (A-Z)';
    }

    // Check for at least one lowercase letter
    if (!password.contains(RegExp(r'[a-z]'))) {
      return 'Password must contain at least one lowercase letter (a-z)';
    }

    // Check for at least one number
    if (!password.contains(RegExp(r'[0-9]'))) {
      return 'Password must contain at least one number (0-9)';
    }

    // Check for at least one special character
    // Special chars: !@#$%^&*()._-
    final hasSpecialChar = RegExp('[!@#\$%^&*()._-]').hasMatch(password);
    if (!hasSpecialChar) {
      return 'Password must contain at least one special character (!@#\$%^&*)';
    }

    // All checks passed
    return null;
  }

  /// Checks if password is strong (returns bool instead of error message)
  /// Useful for UI indicators (green checkmark, etc)
  static bool isStrong(String? password) {
    return password != null && validate(password) == null;
  }

  /// Returns a list of what's missing from the password
  /// Useful for showing real-time validation feedback
  static List<String> getMissingRequirements(String? password) {
    final missing = <String>[];

    if (password == null || password.isEmpty) {
      return ['Password required'];
    }

    if (password.length < 8) {
      missing.add('At least 8 characters');
    }

    if (!password.contains(RegExp(r'[A-Z]'))) {
      missing.add('One uppercase letter (A-Z)');
    }

    if (!password.contains(RegExp(r'[a-z]'))) {
      missing.add('One lowercase letter (a-z)');
    }

    if (!password.contains(RegExp(r'[0-9]'))) {
      missing.add('One number (0-9)');
    }

    if (!RegExp('[!@#\$%^&*()._-]').hasMatch(password)) {
      missing.add('One special character (!@#\$%^&*)');
    }

    return missing;
  }
}
