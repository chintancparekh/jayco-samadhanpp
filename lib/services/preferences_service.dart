import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';

class PreferencesService extends ChangeNotifier {
  static final PreferencesService _instance = PreferencesService._internal();

  static final _supabase = Supabase.instance.client;
  late SharedPreferences _localStorage;

  // Preference values
  String _theme = 'light';
  String _language = 'en';
  bool _notificationsEnabled = true;
  String _documentViewType = 'list';
  String _sortBy = 'date';
  String _sortOrder = 'desc';
  bool _autoBackupEnabled = true;

  // Getters
  String get theme => _theme;
  String get language => _language;
  bool get notificationsEnabled => _notificationsEnabled;
  String get documentViewType => _documentViewType;
  String get sortBy => _sortBy;
  String get sortOrder => _sortOrder;
  bool get autoBackupEnabled => _autoBackupEnabled;

  factory PreferencesService() {
    return _instance;
  }

  PreferencesService._internal();

  // =========================================================================
  // INITIALIZATION
  // =========================================================================

  /// Initialize preferences service (call on app startup)
  Future<void> initialize() async {
    try {
      _localStorage = await SharedPreferences.getInstance();
      print('DEBUG PREFERENCES: Service initialized');
      notifyListeners();
    } catch (e) {
      print('DEBUG PREFERENCES: Initialization error: $e');
    }
  }

  /// Load preferences from Supabase when user logs in (multi-device sync)
  Future<void> loadFromSupabase() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG PREFERENCES: No user ID, loading local defaults');
        await _loadLocalPreferences();
        return;
      }

      print('DEBUG PREFERENCES: Loading preferences from Supabase for $userId');

      final response = await _supabase
          .from('user_preferences')
          .select()
          .eq('user_id', userId)
          .single();

      print('DEBUG PREFERENCES: ✓ Loaded from Supabase');
      _theme = response['theme'] ?? 'light';
      _language = response['language'] ?? 'en';
      _notificationsEnabled = response['notifications_enabled'] ?? true;
      _documentViewType = response['document_view_type'] ?? 'list';
      _sortBy = response['sort_by'] ?? 'date';
      _sortOrder = response['sort_order'] ?? 'desc';
      _autoBackupEnabled = response['auto_backup_enabled'] ?? true;

      // Cache locally
      await _saveLocalPreferences();
    } catch (e) {
      print(
          'DEBUG PREFERENCES: Failed to load from Supabase (using local cache): $e');
      await _loadLocalPreferences();
    }
    notifyListeners();
  }

  /// Load preferences from local storage
  Future<void> _loadLocalPreferences() async {
    try {
      _theme = _localStorage.getString('pref_theme') ?? 'light';
      _language = _localStorage.getString('pref_language') ?? 'en';
      _notificationsEnabled =
          _localStorage.getBool('pref_notifications_enabled') ?? true;
      _documentViewType =
          _localStorage.getString('pref_document_view_type') ?? 'list';
      _sortBy = _localStorage.getString('pref_sort_by') ?? 'date';
      _sortOrder = _localStorage.getString('pref_sort_order') ?? 'desc';
      _autoBackupEnabled =
          _localStorage.getBool('pref_auto_backup_enabled') ?? true;

      print('DEBUG PREFERENCES: ✓ Loaded from local storage');
    } catch (e) {
      print('DEBUG PREFERENCES: Error loading local preferences: $e');
    }
  }

  // =========================================================================
  // SETTERS (with Supabase sync)
  // =========================================================================

  /// Update theme (syncs to Supabase)
  Future<void> setTheme(String value) async {
    _theme = value;
    await _savePreferences('theme', value);
    notifyListeners();
  }

  /// Update language (syncs to Supabase)
  Future<void> setLanguage(String value) async {
    _language = value;
    await _savePreferences('language', value);
    notifyListeners();
  }

  /// Update notifications enabled (syncs to Supabase)
  Future<void> setNotificationsEnabled(bool value) async {
    _notificationsEnabled = value;
    await _savePreferences('notifications_enabled', value);
    notifyListeners();
  }

  /// Update document view type (syncs to Supabase)
  Future<void> setDocumentViewType(String value) async {
    _documentViewType = value;
    await _savePreferences('document_view_type', value);
    notifyListeners();
  }

  /// Update sort by (syncs to Supabase)
  Future<void> setSortBy(String value) async {
    _sortBy = value;
    await _savePreferences('sort_by', value);
    notifyListeners();
  }

  /// Update sort order (syncs to Supabase)
  Future<void> setSortOrder(String value) async {
    _sortOrder = value;
    await _savePreferences('sort_order', value);
    notifyListeners();
  }

  /// Update auto backup enabled (syncs to Supabase)
  Future<void> setAutoBackupEnabled(bool value) async {
    _autoBackupEnabled = value;
    await _savePreferences('auto_backup_enabled', value);
    notifyListeners();
  }

  // =========================================================================
  // SYNC TO BOTH LOCAL & SUPABASE
  // =========================================================================

  /// Save preference to both local storage and Supabase
  Future<void> _savePreferences(String key, dynamic value) async {
    try {
      // Save locally first (quick)
      await _saveLocalPreference(key, value);

      // Sync to Supabase in background (non-blocking)
      _syncPreferenceToSupabase(key, value);

      print('DEBUG PREFERENCES: Saved $key = $value');
    } catch (e) {
      print('DEBUG PREFERENCES: Error saving preference: $e');
    }
  }

  /// Save single preference to local storage
  Future<void> _saveLocalPreference(String key, dynamic value) async {
    try {
      final prefKey = 'pref_$key';
      if (value is String) {
        await _localStorage.setString(prefKey, value);
      } else if (value is bool) {
        await _localStorage.setBool(prefKey, value);
      } else if (value is int) {
        await _localStorage.setInt(prefKey, value);
      }
    } catch (e) {
      print('DEBUG PREFERENCES: Error saving local preference: $e');
    }
  }

  /// Save all preferences to local storage
  Future<void> _saveLocalPreferences() async {
    try {
      await _localStorage.setString('pref_theme', _theme);
      await _localStorage.setString('pref_language', _language);
      await _localStorage.setBool(
          'pref_notifications_enabled', _notificationsEnabled);
      await _localStorage.setString(
          'pref_document_view_type', _documentViewType);
      await _localStorage.setString('pref_sort_by', _sortBy);
      await _localStorage.setString('pref_sort_order', _sortOrder);
      await _localStorage.setBool(
          'pref_auto_backup_enabled', _autoBackupEnabled);
    } catch (e) {
      print('DEBUG PREFERENCES: Error saving all local preferences: $e');
    }
  }

  /// Sync preference to Supabase (non-blocking background)
  void _syncPreferenceToSupabase(String key, dynamic value) {
    Future.microtask(() async {
      try {
        final userId = AuthService.getCurrentUserId();
        if (userId == null) return;

        final updateData = {
          'updated_at': DateTime.now().toIso8601String(),
        };

        // Add the specific preference to update
        updateData[key] = value;

        await _supabase
            .from('user_preferences')
            .update(updateData)
            .eq('user_id', userId);

        print('DEBUG PREFERENCES: ✓ Synced $key to Supabase in background');
      } catch (e) {
        print(
            'DEBUG PREFERENCES: Background sync failed (non-critical, using local): $e');
        // Non-critical - app continues, preference still in local storage
      }
    });
  }

  /// Clear user preferences (called on logout)
  Future<void> clearPreferences() async {
    try {
      // Reset to defaults
      _theme = 'light';
      _language = 'en';
      _notificationsEnabled = true;
      _documentViewType = 'list';
      _sortBy = 'date';
      _sortOrder = 'desc';
      _autoBackupEnabled = true;

      // Clear local storage
      await _localStorage.clear();

      print('DEBUG PREFERENCES: Preferences cleared');
      notifyListeners();
    } catch (e) {
      print('DEBUG PREFERENCES: Error clearing preferences: $e');
    }
  }

  // =========================================================================
  // RESET TO DEFAULTS
  // =========================================================================

  /// Reset all preferences to defaults (both local and Supabase)
  Future<void> resetToDefaults() async {
    try {
      _theme = 'light';
      _language = 'en';
      _notificationsEnabled = true;
      _documentViewType = 'list';
      _sortBy = 'date';
      _sortOrder = 'desc';
      _autoBackupEnabled = true;

      await _saveLocalPreferences();

      // Sync all defaults to Supabase
      final userId = AuthService.getCurrentUserId();
      if (userId != null) {
        _syncAllToSupabase();
      }

      print('DEBUG PREFERENCES: Reset to defaults');
      notifyListeners();
    } catch (e) {
      print('DEBUG PREFERENCES: Error resetting preferences: $e');
    }
  }

  /// Sync all preferences to Supabase
  void _syncAllToSupabase() {
    Future.microtask(() async {
      try {
        final userId = AuthService.getCurrentUserId();
        if (userId == null) return;

        await _supabase.from('user_preferences').update({
          'theme': _theme,
          'language': _language,
          'notifications_enabled': _notificationsEnabled,
          'document_view_type': _documentViewType,
          'sort_by': _sortBy,
          'sort_order': _sortOrder,
          'auto_backup_enabled': _autoBackupEnabled,
          'updated_at': DateTime.now().toIso8601String(),
        }).eq('user_id', userId);

        print('DEBUG PREFERENCES: ✓ All preferences synced to Supabase');
      } catch (e) {
        print('DEBUG PREFERENCES: Error syncing all to Supabase: $e');
      }
    });
  }
}
