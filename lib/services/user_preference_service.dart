import 'package:supabase_flutter/supabase_flutter.dart';
import 'timezone_service.dart';
import 'auth_service.dart';

class UserPreferenceService {
  static final UserPreferenceService _instance =
      UserPreferenceService._internal();

  factory UserPreferenceService() {
    return _instance;
  }

  UserPreferenceService._internal();

  final _supabase = Supabase.instance.client;

  /// Get user's timezone preference (default: India)
  Future<String> getUserTimezone() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return TimezoneService.defaultTimezone;

      final response = await _supabase
          .from('user_preferences')
          .select('timezone')
          .eq('user_id', userId)
          .maybeSingle();

      if (response != null) {
        return response['timezone'] ?? TimezoneService.defaultTimezone;
      }

      return TimezoneService.defaultTimezone;
    } catch (e) {
      print('Error fetching user timezone: $e');
      return TimezoneService.defaultTimezone;
    }
  }

  /// Set user's timezone preference
  Future<bool> setUserTimezone(String timezone) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return false;

      // Check if preference exists
      final existing = await _supabase
          .from('user_preferences')
          .select('id')
          .eq('user_id', userId)
          .maybeSingle();

      if (existing != null) {
        // Update existing
        await _supabase
            .from('user_preferences')
            .update({'timezone': timezone}).eq('user_id', userId);
      } else {
        // Insert new
        await _supabase.from('user_preferences').insert({
          'user_id': userId,
          'timezone': timezone,
        });
      }

      return true;
    } catch (e) {
      print('Error setting user timezone: $e');
      return false;
    }
  }

  /// Get all available timezones
  static Map<String, String> getAvailableTimezones() {
    return TimezoneService.getAvailableTimezones();
  }
}
