import 'package:shared_preferences/shared_preferences.dart';
import 'dart:math';

class CaptchaService {
  static const String _attemptCountKey = 'login_attempts';
  static const String _lastAttemptTimeKey = 'last_attempt_time';
  static const int _maxAttemptsBeforeCaptcha = 3;
  static const int _lockoutDurationMinutes = 2;

  // Get current attempt count
  static Future<int> getAttemptCount() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_attemptCountKey) ?? 0;
  }

  // Increment attempt count
  static Future<void> incrementAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    final currentCount = prefs.getInt(_attemptCountKey) ?? 0;
    await prefs.setInt(_attemptCountKey, currentCount + 1);
    await prefs.setInt(
        _lastAttemptTimeKey, DateTime.now().millisecondsSinceEpoch);
  }

  // Reset attempt count (on successful login)
  static Future<void> resetAttempts() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_attemptCountKey);
    await prefs.remove(_lastAttemptTimeKey);
  }

  // Check if CAPTCHA is required
  static Future<bool> shouldShowCaptcha() async {
    final attemptCount = await getAttemptCount();
    return attemptCount >= _maxAttemptsBeforeCaptcha;
  }

  // Alias for backward compatibility
  static Future<bool> isCaptchaRequired() async {
    return await shouldShowCaptcha();
  }

  // Check if account is locked out
  static Future<bool> isLocked() async {
    final prefs = await SharedPreferences.getInstance();
    final lastAttemptTime = prefs.getInt(_lastAttemptTimeKey);

    if (lastAttemptTime == null) return false;

    final timeDifference =
        DateTime.now().millisecondsSinceEpoch - lastAttemptTime;
    final minutesPassed = timeDifference / (1000 * 60);

    final attemptCount = await getAttemptCount();

    // If more than 5 attempts and less than 15 minutes passed
    if (attemptCount >= 5 && minutesPassed < _lockoutDurationMinutes) {
      return true;
    }

    // If lockout period has passed, reset attempts
    if (minutesPassed >= _lockoutDurationMinutes) {
      await resetAttempts();
      return false;
    }

    return false;
  }

  // Alias for backward compatibility
  static Future<bool> isLockedOut() async {
    return await isLocked();
  }

  // Get remaining lockout time in minutes
  static Future<int> getLockDuration() async {
    final prefs = await SharedPreferences.getInstance();
    final lastAttemptTime = prefs.getInt(_lastAttemptTimeKey);

    if (lastAttemptTime == null) return 0;

    final timeDifference =
        DateTime.now().millisecondsSinceEpoch - lastAttemptTime;
    final minutesPassed = timeDifference / (1000 * 60);

    final remainingTime = _lockoutDurationMinutes - minutesPassed.round();
    return remainingTime > 0 ? remainingTime : 0;
  }

  // Alias for backward compatibility
  static Future<int> getRemainingLockoutTime() async {
    return await getLockDuration();
  }

  // Generate text-based CAPTCHA
  static Map<String, dynamic> generateCaptcha() {
    final random = Random();
    final characters =
        'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // Excluded confusing chars
    final length = 5 + random.nextInt(2); // 5-6 characters

    String captchaText = '';
    for (int i = 0; i < length; i++) {
      captchaText += characters[random.nextInt(characters.length)];
    }

    return {
      'question': captchaText,
      'answer': captchaText,
    };
  }

  // Alias for backward compatibility
  static Map<String, dynamic> generateMathCaptcha() {
    return generateCaptcha();
  }

  // Validate CAPTCHA answer
  static bool validateCaptcha(String userAnswer, String correctAnswer) {
    return userAnswer.trim().toLowerCase() ==
        correctAnswer.trim().toLowerCase();
  }
}
