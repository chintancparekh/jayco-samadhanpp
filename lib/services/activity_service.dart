import 'dart:async';
import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'local_storage_service.dart';
import 'auth_service.dart';

class ActivityService {
  static final ActivityService _instance = ActivityService._internal();

  static final _localStorage = LocalStorageService();
  static final _supabase = Supabase.instance.client;

  // In-memory activity stream for real-time updates (lightweight)
  static late StreamController<ActivityEvent> _activityStream =
      StreamController<ActivityEvent>.broadcast();

  static String? _currentUserId;

  factory ActivityService() {
    return _instance;
  }

  ActivityService._internal();

  Stream<ActivityEvent> get activityStream => _activityStream.stream;

  // =========================================================================
  // ACCOUNT MANAGEMENT
  // =========================================================================

  /// Called when user account switches (logout/login)
  static Future<void> onUserSwitch() async {
    try {
      final newUserId = AuthService.getCurrentUserId();
      if (newUserId != _currentUserId) {
        print(
            'DEBUG ACTIVITY: User switched from $_currentUserId to $newUserId');
        _currentUserId = newUserId;
        // The stream remains open for new activities but old listeners may still have data
        // The stream itself will emit new activities for the new user
      }
    } catch (e) {
      print('Error during user switch in ActivityService: $e');
    }
  }

  /// Clear all activity stream listeners (called on logout)
  static Future<void> clearActivityStream() async {
    try {
      print(
          'DEBUG ACTIVITY: Clearing activity stream for user $_currentUserId');
      // Close the old stream controller
      if (!_activityStream.isClosed) {
        await _activityStream.close();
      }
      // Create a new broadcast stream controller for the next user
      _activityStream = StreamController<ActivityEvent>.broadcast();
      _currentUserId = null;
      print('DEBUG ACTIVITY: Activity stream recreated, ready for next user');
    } catch (e) {
      print('Error clearing activity stream: $e');
    }
  }

  // =========================================================================
  // SUPABASE SYNC (Non-blocking, background)
  // =========================================================================

  /// Sync activity to Supabase in non-blocking background (fire and forget)
  static void _syncActivityToSupabase({
    required String userId,
    required String actionType,
    required String description,
    Map<String, dynamic>? metadata,
  }) {
    // Fire and forget - don't block the main UI thread
    Future.microtask(() async {
      try {
        await _supabase.from('user_activities').insert({
          'user_id': userId,
          'action_type': actionType,
          'description': description,
          'metadata': metadata,
        });
        print(
            'DEBUG ACTIVITY: ✓ Activity synced to Supabase - $actionType: $description');
      } catch (e) {
        print(
            'DEBUG ACTIVITY: Background sync to Supabase failed (non-critical): $e');
        // Non-critical - app continues working, activity still in local storage
      }
    });
  }

  /// Load activities from Supabase when user logs in (for multi-device sync)
  static Future<List<Map<String, dynamic>>> loadActivitiesFromSupabase(
      {int limit = 50}) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      print(
          'DEBUG ACTIVITY: Loading activities from Supabase for user $userId');

      final response = await _supabase
          .from('user_activities')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(limit);

      print(
          'DEBUG ACTIVITY: ✓ Loaded ${response.length} activities from Supabase');
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print(
          'DEBUG ACTIVITY: Failed to load from Supabase (falling back to local): $e');
      return [];
    }
  }

  // =========================================================================
  // LOG ACTIVITIES
  // =========================================================================

  /// Log document activity
  static Future<void> logDocumentActivity({
    required String actionType,
    required String documentName,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG ACTIVITY: No user ID, skipping activity log');
        return;
      }

      // Ensure we're tracking the current user
      if (userId != _currentUserId) {
        _currentUserId = userId;
      }

      const actionDescriptions = {
        'upload': 'Uploaded document',
        'delete': 'Deleted document',
        'rename': 'Renamed document',
        'move': 'Moved document',
        'share': 'Shared document',
        'view': 'Viewed document',
      };

      final description = actionDescriptions[actionType] ?? actionType;
      final fullDescription = '$description: $documentName';

      // Log to local storage
      await _localStorage.logActivity(
        id: '${DateTime.now().millisecondsSinceEpoch}_$actionType',
        userId: userId,
        actionType: 'document_$actionType',
        description: fullDescription,
        metadata: metadata,
      );

      // Broadcast in real-time
      _activityStream.add(
        ActivityEvent(
          type: 'document_$actionType',
          description: fullDescription,
          icon: _getActivityIcon('document_$actionType'),
          color: _getActivityColor('document_$actionType'),
          timestamp: DateTime.now(),
        ),
      );

      // Sync to Supabase in background (non-blocking)
      _syncActivityToSupabase(
        userId: userId,
        actionType: 'document_$actionType',
        description: fullDescription,
        metadata: metadata,
      );

      print(
          'DEBUG ACTIVITY: Document activity logged for user $userId - $fullDescription');
    } catch (e) {
      print('Error logging document activity: $e');
    }
  }

  /// Log folder activity
  static Future<void> logFolderActivity({
    required String actionType,
    required String folderName,
    Map<String, dynamic>? metadata,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG ACTIVITY: No user ID, skipping activity log');
        return;
      }

      // Ensure we're tracking the current user
      if (userId != _currentUserId) {
        _currentUserId = userId;
      }

      const actionDescriptions = {
        'create': 'Created folder',
        'delete': 'Deleted folder',
        'rename': 'Renamed folder',
      };

      final description = actionDescriptions[actionType] ?? actionType;
      final fullDescription = '$description: $folderName';

      await _localStorage.logActivity(
        id: '${DateTime.now().millisecondsSinceEpoch}_$actionType',
        userId: userId,
        actionType: 'folder_$actionType',
        description: fullDescription,
        metadata: metadata,
      );

      _activityStream.add(
        ActivityEvent(
          type: 'folder_$actionType',
          description: fullDescription,
          icon: _getActivityIcon('folder_$actionType'),
          color: _getActivityColor('folder_$actionType'),
          timestamp: DateTime.now(),
        ),
      );

      // Sync to Supabase in background (non-blocking)
      _syncActivityToSupabase(
        userId: userId,
        actionType: 'folder_$actionType',
        description: fullDescription,
        metadata: metadata,
      );

      print(
          'DEBUG ACTIVITY: Folder activity logged for user $userId - $fullDescription');
    } catch (e) {
      print('Error logging folder activity: $e');
    }
  }

  /// Log PDF conversion activity
  static Future<void> logPdfActivity({
    required String pdfName,
    required int imageCount,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG ACTIVITY: No user ID, skipping activity log');
        return;
      }

      // Ensure we're tracking the current user
      if (userId != _currentUserId) {
        _currentUserId = userId;
      }

      final description = 'Created PDF: $pdfName ($imageCount images)';

      await _localStorage.logActivity(
        id: '${DateTime.now().millisecondsSinceEpoch}_pdf_create',
        userId: userId,
        actionType: 'pdf_created',
        description: description,
        metadata: {'image_count': imageCount},
      );

      _activityStream.add(
        ActivityEvent(
          type: 'pdf_created',
          description: description,
          icon: _getActivityIcon('pdf_created'),
          color: _getActivityColor('pdf_created'),
          timestamp: DateTime.now(),
        ),
      );

      // Sync to Supabase in background (non-blocking)
      _syncActivityToSupabase(
        userId: userId,
        actionType: 'pdf_created',
        description: description,
        metadata: {'image_count': imageCount},
      );

      print(
          'DEBUG ACTIVITY: PDF activity logged for user $userId - $description');
    } catch (e) {
      print('Error logging PDF activity: $e');
    }
  }

  /// Log issue submission activity
  static Future<void> logFeedbackActivity({
    required String sentiment,
    required int imageCount,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG ACTIVITY: No user ID, skipping activity log');
        return;
      }

      // Ensure we're tracking the current user
      if (userId != _currentUserId) {
        _currentUserId = userId;
      }

      final description =
          'Submitted issue (${_getIssueCategoryLabel(sentiment)})${imageCount > 0 ? ' with $imageCount image(s)' : ''}';

      await _localStorage.logActivity(
        id: '${DateTime.now().millisecondsSinceEpoch}_feedback_submit',
        userId: userId,
        actionType: 'feedback_submitted',
        description: description,
        metadata: {
          'sentiment': sentiment,
          'image_count': imageCount,
        },
      );

      _activityStream.add(
        ActivityEvent(
          type: 'feedback_submitted',
          description: description,
          icon: _getActivityIcon('feedback_submitted'),
          color: _getActivityColor('feedback_submitted'),
          timestamp: DateTime.now(),
        ),
      );

      // Sync to Supabase in background (non-blocking)
      _syncActivityToSupabase(
        userId: userId,
        actionType: 'feedback_submitted',
        description: description,
        metadata: {
          'sentiment': sentiment,
          'image_count': imageCount,
        },
      );

      print(
          'DEBUG ACTIVITY: Issue activity logged for user $userId - $description');
    } catch (e) {
      print('Error logging issue activity: $e');
    }
  }

  /// Get issue category display label (matches FeedbackService)
  static String _getIssueCategoryLabel(String sentiment) {
    switch (sentiment.toLowerCase()) {
      case 'complaint':
        return 'Bug Report';
      case 'query':
        return 'Support Request';
      case 'suggestion':
        return 'Enhancement';
      case 'general':
        return 'General Issue';
      default:
        return 'Issue';
    }
  }

  // =========================================================================
  // GET ACTIVITIES
  // =========================================================================

  Future<List<Map<String, dynamic>>> getRecentActivities(
      {int limit = 50}) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      return await _localStorage.getRecentActivities(
        userId: userId,
        limit: limit,
      );
    } catch (e) {
      print('Error getting recent activities: $e');
      return [];
    }
  }

  Future<void> clearAllActivities() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return;

      await _localStorage.clearActivities(userId: userId);
      print('DEBUG ACTIVITY: All activities cleared');
    } catch (e) {
      print('Error clearing activities: $e');
    }
  }

  /// Auto-cleanup old activities (older than 7 days)
  Future<void> cleanupOldActivities() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return;

      await _localStorage.deleteOldActivities(
        userId: userId,
        olderThan: const Duration(days: 7),
      );
      print('DEBUG ACTIVITY: Cleaned up activities older than 7 days');
    } catch (e) {
      print('Error cleaning up old activities: $e');
    }
  }

  // =========================================================================
  // LOGIN/LOGOUT & DEVICE TRACKING
  // =========================================================================

  /// Get device information
  static Map<String, String> _getDeviceInfo() {
    try {
      final platform = Platform.operatingSystem;
      final isAndroid = Platform.isAndroid;
      final isIOS = Platform.isIOS;

      String deviceType = 'Unknown';
      String os = 'Unknown';

      if (isAndroid) {
        deviceType = 'Mobile (Android)';
        os = 'Android';
      } else if (isIOS) {
        deviceType = 'Mobile (iOS)';
        os = 'iOS';
      } else if (Platform.isWindows) {
        deviceType = 'Desktop (Windows)';
        os = 'Windows';
      } else if (Platform.isLinux) {
        deviceType = 'Desktop (Linux)';
        os = 'Linux';
      } else if (Platform.isMacOS) {
        deviceType = 'Desktop (macOS)';
        os = 'macOS';
      }

      return {
        'device_type': deviceType,
        'os': os,
        'platform': platform,
      };
    } catch (e) {
      print('Error getting device info: $e');
      return {
        'device_type': 'Unknown Device',
        'os': 'Unknown OS',
        'platform': 'unknown',
      };
    }
  }

  /// Log account login with device information
  static Future<void> logLoginActivity({
    required String email,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG ACTIVITY: No user ID for login logging');
        return;
      }

      final deviceInfo = _getDeviceInfo();
      final description =
          'Logged in on ${deviceInfo['device_type']} (${deviceInfo['os']})';

      // Log to local storage
      await _localStorage.logActivity(
        id: '${DateTime.now().millisecondsSinceEpoch}_login',
        userId: userId,
        actionType: 'account_login',
        description: description,
        metadata: {
          'email': email,
          'device_type': deviceInfo['device_type'],
          'os': deviceInfo['os'],
          'platform': deviceInfo['platform'],
          'ip_address': 'N/A',
        },
      );

      // Broadcast in real-time
      _activityStream.add(
        ActivityEvent(
          type: 'account_login',
          description: description,
          icon: 'login',
          color: 'green',
          timestamp: DateTime.now(),
        ),
      );

      // Sync to Supabase in background
      _syncActivityToSupabase(
        userId: userId,
        actionType: 'account_login',
        description: description,
        metadata: {
          'email': email,
          'device_type': deviceInfo['device_type'],
          'os': deviceInfo['os'],
          'platform': deviceInfo['platform'],
        },
      );

      print(
          'DEBUG ACTIVITY: ✓ Login activity logged for user $userId on ${deviceInfo['device_type']}');
    } catch (e) {
      print('Error logging login activity: $e');
    }
  }

  /// Log account logout with device information
  static Future<void> logLogoutActivity({
    required String email,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG ACTIVITY: No user ID for logout logging');
        return;
      }

      final deviceInfo = _getDeviceInfo();
      final description =
          'Logged out from ${deviceInfo['device_type']} (${deviceInfo['os']})';

      // Log to local storage
      await _localStorage.logActivity(
        id: '${DateTime.now().millisecondsSinceEpoch}_logout',
        userId: userId,
        actionType: 'account_logout',
        description: description,
        metadata: {
          'email': email,
          'device_type': deviceInfo['device_type'],
          'os': deviceInfo['os'],
          'platform': deviceInfo['platform'],
        },
      );

      // Broadcast in real-time
      _activityStream.add(
        ActivityEvent(
          type: 'account_logout',
          description: description,
          icon: 'logout',
          color: 'red',
          timestamp: DateTime.now(),
        ),
      );

      // Sync to Supabase in background
      _syncActivityToSupabase(
        userId: userId,
        actionType: 'account_logout',
        description: description,
        metadata: {
          'email': email,
          'device_type': deviceInfo['device_type'],
          'os': deviceInfo['os'],
          'platform': deviceInfo['platform'],
        },
      );

      print(
          'DEBUG ACTIVITY: ✓ Logout activity logged for user $userId from ${deviceInfo['device_type']}');
    } catch (e) {
      print('Error logging logout activity: $e');
    }
  }

  static String _getActivityIcon(String actionType) {
    const iconMap = {
      'document_upload': 'upload',
      'document_delete': 'delete',
      'document_rename': 'edit',
      'document_move': 'move',
      'document_share': 'share',
      'document_view': 'visibility',
      'folder_create': 'create_new_folder',
      'folder_delete': 'delete_outline',
      'folder_rename': 'edit_outlined',
      'pdf_created': 'picture_as_pdf',
      'feedback_submitted': 'feedback',
      'account_login': 'login',
      'account_logout': 'logout',
    };
    return iconMap[actionType] ?? 'info_outline';
  }

  static String _getActivityColor(String actionType) {
    const colorMap = {
      'document_upload': 'blue',
      'document_delete': 'red',
      'document_rename': 'purple',
      'document_move': 'green',
      'document_share': 'orange',
      'document_view': 'teal',
      'folder_create': 'blue',
      'folder_delete': 'red',
      'folder_rename': 'purple',
      'pdf_created': 'orange',
      'feedback_submitted': 'cyan',
      'account_login': 'green',
      'account_logout': 'red',
    };
    return colorMap[actionType] ?? 'grey';
  }

  void dispose() {
    _activityStream.close();
  }
}

/// Activity event model for streaming
class ActivityEvent {
  final String type;
  final String description;
  final String icon;
  final String color;
  final DateTime timestamp;

  ActivityEvent({
    required this.type,
    required this.description,
    required this.icon,
    required this.color,
    required this.timestamp,
  });

  String get timeAgo {
    final now = DateTime.now();
    final difference = now.difference(timestamp);

    if (difference.inMinutes < 1) {
      return 'Just now';
    } else if (difference.inHours < 1) {
      return '${difference.inMinutes}m ago';
    } else if (difference.inDays < 1) {
      return '${difference.inHours}h ago';
    } else {
      return '${difference.inDays}d ago';
    }
  }
}
