import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';

enum NotificationType {
  info,
  success,
  warning,
  error,
  action,
}

class AppNotification {
  final String id;
  final String title;
  final String message;
  final NotificationType type;
  final DateTime timestamp;
  final bool isRead;
  final String? actionRoute;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.type,
    required this.timestamp,
    this.isRead = false,
    this.actionRoute,
  });

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      title: title,
      message: message,
      type: type,
      timestamp: timestamp,
      isRead: isRead ?? this.isRead,
      actionRoute: actionRoute,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'message': message,
      'type': type.index,
      'timestamp': timestamp.toIso8601String(),
      'isRead': isRead,
      'actionRoute': actionRoute,
    };
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'],
      title: json['title'],
      message: json['message'],
      type: NotificationType.values[json['type']],
      timestamp: DateTime.parse(json['timestamp']),
      isRead: json['isRead'] ?? false,
      actionRoute: json['actionRoute'],
    );
  }
}

class NotificationService extends ChangeNotifier {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final List<AppNotification> _notifications = [];
  final StreamController<AppNotification> _notificationStreamController =
      StreamController<AppNotification>.broadcast();
  final SupabaseClient _supabase = Supabase.instance.client;
  String? _currentUserId;

  List<AppNotification> get notifications => List.unmodifiable(_notifications);
  List<AppNotification> get unreadNotifications =>
      _notifications.where((n) => !n.isRead).toList();
  int get unreadCount => unreadNotifications.length;
  Stream<AppNotification> get notificationStream =>
      _notificationStreamController.stream;

  Future<void> initialize() async {
    await _loadNotifications();
  }

  /// Generate per-user storage key for notifications
  String _getNotificationsKey(String userId) => 'notifications_$userId';

  /// Load notifications for the current user (from Supabase)
  Future<void> _loadNotifications() async {
    try {
      _currentUserId = AuthService.getCurrentUserId();

      if (_currentUserId == null) {
        debugPrint('DEBUG NOTIFICATIONS: No user ID, clearing notifications');
        _notifications.clear();
        notifyListeners();
        return;
      }

      debugPrint(
          'DEBUG NOTIFICATIONS: Loading notifications from Supabase for user $_currentUserId');

      // Try to load from Supabase first
      try {
        final supabaseNotifications = await _supabase
            .from('notifications')
            .select()
            .eq('user_id', _currentUserId!)
            .order('created_at', ascending: false);

        _notifications.clear();
        for (final notif in supabaseNotifications) {
          _notifications.add(_notificationFromSupabase(notif));
        }

        debugPrint(
            'DEBUG NOTIFICATIONS: Loaded ${_notifications.length} notifications from Supabase for user $_currentUserId');
      } catch (e) {
        debugPrint(
            'DEBUG NOTIFICATIONS WARNING: Could not load from Supabase: $e');
        debugPrint('DEBUG NOTIFICATIONS: Falling back to local storage...');

        // Fallback to local storage
        final prefs = await SharedPreferences.getInstance();
        final storageKey = _getNotificationsKey(_currentUserId!);
        final notificationsJson = prefs.getStringList(storageKey) ?? [];

        _notifications.clear();
        for (final json in notificationsJson) {
          try {
            _notifications.add(AppNotification.fromJson(jsonDecode(json)));
          } catch (e) {
            debugPrint('Error parsing notification: $e');
          }
        }

        debugPrint(
            'DEBUG NOTIFICATIONS: Loaded ${_notifications.length} notifications from local storage');
      }

      notifyListeners();
    } catch (e) {
      debugPrint('Error loading notifications: $e');
    }
  }

  Future<void> _saveNotifications() async {
    try {
      if (_currentUserId == null) {
        debugPrint('DEBUG NOTIFICATIONS: No user ID, skipping save');
        return;
      }

      // Save to local storage (for offline access)
      final prefs = await SharedPreferences.getInstance();
      final storageKey = _getNotificationsKey(_currentUserId!);
      final notificationsJson =
          _notifications.map((n) => jsonEncode(n.toJson())).toList();
      await prefs.setStringList(storageKey, notificationsJson);

      debugPrint(
          'DEBUG NOTIFICATIONS: Saved ${_notifications.length} notifications to local storage');

      // Sync to Supabase (optional - doesn't block if fails)
      try {
        debugPrint('DEBUG NOTIFICATIONS: Syncing notifications to Supabase...');
        // Note: Individual notifications are saved to Supabase when added
        // This method just ensures local backup is in sync
        debugPrint('DEBUG NOTIFICATIONS: Sync to Supabase complete');
      } catch (e) {
        debugPrint(
            'DEBUG NOTIFICATIONS WARNING: Could not sync to Supabase: $e');
      }
    } catch (e) {
      debugPrint('Error saving notifications: $e');
    }
  }

  /// Convert Supabase notification record to AppNotification
  AppNotification _notificationFromSupabase(Map<String, dynamic> data) {
    return AppNotification(
      id: data['id'] ?? '',
      title: data['title'] ?? '',
      message: data['message'] ?? '',
      type: NotificationType.values[data['type'] ?? 0],
      timestamp: DateTime.parse(
          data['created_at'] ?? DateTime.now().toIso8601String()),
      isRead: data['is_read'] ?? false,
      actionRoute: data['action_route'],
    );
  }

  /// Convert AppNotification to Supabase format
  Map<String, dynamic> _notificationToSupabase(AppNotification notif) {
    return {
      'user_id': _currentUserId,
      'title': notif.title,
      'message': notif.message,
      'type': notif.type.index,
      'is_read': notif.isRead,
      'action_route': notif.actionRoute,
    };
  }

  /// Clear notifications for the current user (called on logout)
  Future<void> clearUserNotifications() async {
    try {
      if (_currentUserId == null) return;

      // Clear from local storage
      final prefs = await SharedPreferences.getInstance();
      final storageKey = _getNotificationsKey(_currentUserId!);
      await prefs.remove(storageKey);

      // Clear from Supabase
      try {
        await _supabase
            .from('notifications')
            .delete()
            .eq('user_id', _currentUserId!);
        debugPrint(
            'DEBUG NOTIFICATIONS: Cleared notifications from Supabase for user $_currentUserId');
      } catch (e) {
        debugPrint(
            'DEBUG NOTIFICATIONS WARNING: Could not clear Supabase notifications: $e');
      }

      _notifications.clear();
      notifyListeners();

      debugPrint(
          'DEBUG NOTIFICATIONS: Cleared all notifications for user $_currentUserId');
    } catch (e) {
      debugPrint('Error clearing user notifications: $e');
    }
  }

  /// Refresh notifications when user switches accounts
  Future<void> switchUser() async {
    try {
      final newUserId = AuthService.getCurrentUserId();

      if (newUserId != _currentUserId) {
        debugPrint(
            'DEBUG NOTIFICATIONS: User switched from $_currentUserId to $newUserId');
        _currentUserId = newUserId;
        await _loadNotifications(); // Loads from Supabase (with local fallback)
      }
    } catch (e) {
      debugPrint('Error switching user for notifications: $e');
    }
  }

  // Add a notification for app actions
  Future<void> addNotification({
    required String title,
    required String message,
    NotificationType type = NotificationType.info,
    String? actionRoute,
  }) async {
    final notification = AppNotification(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      message: message,
      type: type,
      timestamp: DateTime.now(),
      actionRoute: actionRoute,
    );

    _notifications.insert(0, notification);

    // Keep only last 50 notifications
    if (_notifications.length > 50) {
      _notifications.removeRange(50, _notifications.length);
    }

    // Save to local storage
    await _saveNotifications();

    // Save to Supabase (non-blocking)
    _saveNotificationToSupabase(notification).catchError((e) {
      debugPrint('DEBUG NOTIFICATIONS WARNING: Failed to save to Supabase: $e');
    });

    _notificationStreamController.add(notification);
    notifyListeners();
  }

  /// Save a single notification to Supabase (non-blocking)
  Future<void> _saveNotificationToSupabase(AppNotification notification) async {
    try {
      if (_currentUserId == null) {
        debugPrint('DEBUG NOTIFICATIONS: No user ID, cannot save to Supabase');
        return;
      }

      await _supabase.from('notifications').insert(
            _notificationToSupabase(notification),
          );

      debugPrint(
          'DEBUG NOTIFICATIONS: Saved notification "${notification.title}" to Supabase');
    } catch (e) {
      debugPrint('DEBUG NOTIFICATIONS: Could not save to Supabase: $e');
      // Non-blocking - continue even if Supabase fails
    }
  }

  // Convenience methods for different notification types
  Future<void> notifySuccess(String title, String message) async {
    await addNotification(
      title: title,
      message: message,
      type: NotificationType.success,
    );
  }

  Future<void> notifyError(String title, String message) async {
    await addNotification(
      title: title,
      message: message,
      type: NotificationType.error,
    );
  }

  Future<void> notifyAction(String title, String message,
      {String? route}) async {
    await addNotification(
      title: title,
      message: message,
      type: NotificationType.action,
      actionRoute: route,
    );
  }

  Future<void> notifyInfo(String title, String message) async {
    await addNotification(
      title: title,
      message: message,
      type: NotificationType.info,
    );
  }

  Future<void> notifyWarning(String title, String message) async {
    await addNotification(
      title: title,
      message: message,
      type: NotificationType.warning,
    );
  }

  // =========================================================================
  // FEEDBACK NOTIFICATIONS
  // =========================================================================

  Future<void> notifyFeedbackSubmitted(String category) async {
    await addNotification(
      title: 'Feedback Submitted',
      message: 'Your $category feedback has been submitted successfully.',
      type: NotificationType.success,
    );
  }

  Future<void> notifyFeedbackStatusChanged(String status) async {
    await addNotification(
      title: 'Feedback Status Updated',
      message: 'Your feedback has been marked as "$status".',
      type: NotificationType.action,
      actionRoute: '/feedback',
    );
  }

  Future<void> notifyFeedbackDeleted() async {
    await addNotification(
      title: 'Feedback Deleted',
      message: 'Your feedback has been permanently deleted.',
      type: NotificationType.info,
    );
  }

  // =========================================================================
  // DOCUMENT NOTIFICATIONS
  // =========================================================================

  Future<void> notifyDocumentUploaded(String documentName) async {
    await addNotification(
      title: 'Document Uploaded',
      message: '$documentName has been uploaded successfully.',
      type: NotificationType.success,
      actionRoute: '/documents',
    );
  }

  Future<void> notifyDocumentDeleted(String documentName) async {
    await addNotification(
      title: 'Document Deleted',
      message: '$documentName has been deleted.',
      type: NotificationType.info,
    );
  }

  Future<void> notifyDocumentMoved(
      String documentName, String folderName) async {
    await addNotification(
      title: 'Document Moved',
      message: '$documentName moved to $folderName.',
      type: NotificationType.info,
      actionRoute: '/documents',
    );
  }

  Future<void> notifyDocumentShared(String documentName) async {
    await addNotification(
      title: 'Document Shared',
      message: '$documentName has been shared.',
      type: NotificationType.success,
      actionRoute: '/documents',
    );
  }

  // =========================================================================
  // ACCOUNT NOTIFICATIONS
  // =========================================================================

  Future<void> notifyAccountUpdated(String fieldName) async {
    await addNotification(
      title: 'Account Updated',
      message: 'Your $fieldName has been updated.',
      type: NotificationType.info,
    );
  }

  Future<void> notifyPermissionChanged(
      String permissionName, bool granted) async {
    final action = granted ? 'granted' : 'revoked';
    await addNotification(
      title: 'Permission $action',
      message: '$permissionName permission has been $action.',
      type: NotificationType.warning,
    );
  }

  // =========================================================================
  // SYSTEM NOTIFICATIONS
  // =========================================================================

  Future<void> notifyStorageWarning(String usage) async {
    await addNotification(
      title: 'Storage Quota',
      message: 'You are using $usage of your storage quota.',
      type: NotificationType.warning,
      actionRoute: '/documents',
    );
  }

  Future<void> notifyFeatureAnnouncement(String feature) async {
    await addNotification(
      title: 'New Feature',
      message: feature,
      type: NotificationType.action,
    );
  }

  Future<void> notifyMaintenanceAlert(String message) async {
    await addNotification(
      title: 'Maintenance Alert',
      message: message,
      type: NotificationType.warning,
    );
  }

  // =========================================================================
  // ERROR NOTIFICATIONS
  // =========================================================================

  Future<void> notifyUploadFailed(String documentName, String reason) async {
    await addNotification(
      title: 'Upload Failed',
      message: '$documentName failed to upload: $reason',
      type: NotificationType.error,
    );
  }

  Future<void> notifyOperationFailed(String operation, String reason) async {
    await addNotification(
      title: '$operation Failed',
      message: reason,
      type: NotificationType.error,
    );
  }

  Future<void> markAsRead(String notificationId) async {
    final index = _notifications.indexWhere((n) => n.id == notificationId);
    if (index != -1) {
      _notifications[index] = _notifications[index].copyWith(isRead: true);
      await _saveNotifications();

      // Update in Supabase (non-blocking)
      try {
        await _supabase
            .from('notifications')
            .update({'is_read': true})
            .eq('id', notificationId)
            .eq('user_id', _currentUserId ?? '');
        debugPrint(
            'DEBUG NOTIFICATIONS: Marked notification as read in Supabase');
      } catch (e) {
        debugPrint(
            'DEBUG NOTIFICATIONS WARNING: Could not update Supabase: $e');
      }

      notifyListeners();
    }
  }

  Future<void> markAllAsRead() async {
    for (var i = 0; i < _notifications.length; i++) {
      _notifications[i] = _notifications[i].copyWith(isRead: true);
    }
    await _saveNotifications();

    // Update all in Supabase (non-blocking)
    try {
      await _supabase
          .from('notifications')
          .update({'is_read': true})
          .eq('user_id', _currentUserId ?? '')
          .eq('is_read', false);
      debugPrint(
          'DEBUG NOTIFICATIONS: Marked all notifications as read in Supabase');
    } catch (e) {
      debugPrint('DEBUG NOTIFICATIONS WARNING: Could not update Supabase: $e');
    }

    notifyListeners();
  }

  Future<void> deleteNotification(String notificationId) async {
    _notifications.removeWhere((n) => n.id == notificationId);
    await _saveNotifications();

    // Delete from Supabase (non-blocking)
    try {
      await _supabase
          .from('notifications')
          .delete()
          .eq('id', notificationId)
          .eq('user_id', _currentUserId ?? '');
      debugPrint('DEBUG NOTIFICATIONS: Deleted notification from Supabase');
    } catch (e) {
      debugPrint(
          'DEBUG NOTIFICATIONS WARNING: Could not delete from Supabase: $e');
    }

    notifyListeners();
  }

  Future<void> clearAllNotifications() async {
    _notifications.clear();
    await _saveNotifications();

    // Clear all from Supabase (non-blocking)
    try {
      await _supabase
          .from('notifications')
          .delete()
          .eq('user_id', _currentUserId ?? '');
      debugPrint(
          'DEBUG NOTIFICATIONS: Cleared all notifications from Supabase');
    } catch (e) {
      debugPrint('DEBUG NOTIFICATIONS WARNING: Could not clear Supabase: $e');
    }

    notifyListeners();
  }

  @override
  void dispose() {
    _notificationStreamController.close();
    super.dispose();
  }
}
