import 'package:intl/intl.dart';

class TimezoneService {
  // Default timezone for India
  static const String defaultTimezone = 'Asia/Kolkata';

  /// Format DateTime to user's timezone
  static String formatToUserTimezone(
    DateTime dateTime, {
    String timezone = defaultTimezone,
    String format = 'dd MMM, hh:mm a',
  }) {
    try {
      // Create timezone-aware formatter
      final formatter = DateFormat(format);

      // Convert to IST
      final istTime = dateTime.add(const Duration(hours: 5, minutes: 30));

      return formatter.format(istTime);
    } catch (e) {
      print('Error formatting timezone: $e');
      return dateTime.toString();
    }
  }

  /// Get time ago string with timezone awareness
  static String getTimeAgoWithTimezone(
    DateTime timestamp, {
    String timezone = defaultTimezone,
  }) {
    final now = DateTime.now();

    // Convert to IST
    final istNow = now.add(const Duration(hours: 5, minutes: 30));
    final istTime = timestamp.add(const Duration(hours: 5, minutes: 30));

    final difference = istNow.difference(istTime);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays}d ago';
    } else {
      return formatToUserTimezone(timestamp, timezone: timezone);
    }
  }

  /// Get IST time string in readable format
  static String getISTTimeString(DateTime dateTime) {
    try {
      final istTime = dateTime.add(const Duration(hours: 5, minutes: 30));
      return DateFormat('dd MMM yyyy, hh:mm a').format(istTime);
    } catch (e) {
      return dateTime.toString();
    }
  }

  /// Get available timezones (for future user preference)
  static Map<String, String> getAvailableTimezones() {
    return {
      'Asia/Kolkata': 'India Standard Time (IST) - UTC+5:30',
      'Asia/Dubai': 'Gulf Standard Time (GST) - UTC+4:00',
      'Asia/Bangkok': 'Indochina Time (ICT) - UTC+7:00',
      'Asia/Singapore': 'Singapore Time (SGT) - UTC+8:00',
      'Asia/Hong_Kong': 'Hong Kong Time (HKT) - UTC+8:00',
      'Asia/Tokyo': 'Japan Standard Time (JST) - UTC+9:00',
      'America/New_York': 'Eastern Time (ET) - UTC-5:00',
      'America/Chicago': 'Central Time (CT) - UTC-6:00',
      'America/Denver': 'Mountain Time (MT) - UTC-7:00',
      'America/Los_Angeles': 'Pacific Time (PT) - UTC-8:00',
      'Europe/London': 'Greenwich Mean Time (GMT) - UTC+0:00',
      'Europe/Paris': 'Central European Time (CET) - UTC+1:00',
      'Europe/Moscow': 'Moscow Standard Time (MSK) - UTC+3:00',
      'Australia/Sydney': 'Australian Eastern Time (AEST) - UTC+10:00',
    };
  }

  /// Convert DateTime to IST
  static DateTime toIST(DateTime utcTime) {
    return utcTime.add(const Duration(hours: 5, minutes: 30));
  }
}
