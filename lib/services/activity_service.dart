import 'dart:async';
import 'local_storage_service.dart';
import 'auth_service.dart';

class ActivityService {
  static final ActivityService _instance = ActivityService._internal();

  static final _localStorage = LocalStorageService();

  // In-memory activity stream for real-time updates (lightweight)
  static final StreamController<ActivityEvent> _activityStream =
      StreamController<ActivityEvent>.broadcast();

  factory ActivityService() {
    return _instance;
  }

  ActivityService._internal();

  Stream<ActivityEvent> get activityStream => _activityStream.stream;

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
      if (userId == null) return;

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

      print('DEBUG ACTIVITY: Document activity logged - $fullDescription');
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
      if (userId == null) return;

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

      print('DEBUG ACTIVITY: Folder activity logged - $fullDescription');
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
      if (userId == null) return;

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

      print('DEBUG ACTIVITY: PDF activity logged - $description');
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
      if (userId == null) return;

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

      print('DEBUG ACTIVITY: Issue activity logged - $description');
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
  // HELPERS
  // =========================================================================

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
