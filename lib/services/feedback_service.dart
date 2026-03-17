import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'local_storage_service.dart';
import 'activity_service.dart';
import 'auth_service.dart';

class FeedbackService {
  static final _supabase = Supabase.instance.client;
  static final _localStorage = LocalStorageService();

  // =========================================================================
  // OFFLINE DRAFT SUPPORT
  // =========================================================================

  /// Save feedback as draft locally (offline support)
  static Future<String> saveFeedbackDraft({
    required String commentText,
    required String sentiment,
    required List<String> attachmentPaths,
  }) async {
    try {
      if (commentText.isEmpty) {
        throw Exception('Comment cannot be empty');
      }

      final draftId =
          'draft_${DateTime.now().millisecondsSinceEpoch}_${sentiment.hashCode}';

      await _localStorage.saveFeedbackDraft(
        id: draftId,
        commentText: commentText,
        sentiment: sentiment,
        attachmentPaths: attachmentPaths,
      );

      print('DEBUG FEEDBACK: Draft saved locally: $draftId');
      return draftId;
    } catch (e) {
      print('Error saving feedback draft: $e');
      rethrow;
    }
  }

  /// Get all pending feedback drafts
  static Future<List<Map<String, dynamic>>> getPendingDrafts() async {
    try {
      return await _localStorage.getPendingFeedbackDrafts();
    } catch (e) {
      print('Error getting pending drafts: $e');
      return [];
    }
  }

  /// Sync offline drafts to Supabase when online
  static Future<void> syncPendingDrafts() async {
    try {
      final drafts = await getPendingDrafts();
      if (drafts.isEmpty) {
        print('DEBUG FEEDBACK: No drafts to sync');
        return;
      }

      print('DEBUG FEEDBACK: Syncing ${drafts.length} feedback draft(s)');

      for (var draft in drafts) {
        try {
          final result = await submitFeedback(
            commentText: draft['comment_text'],
            sentiment: draft['sentiment'],
            attachmentPaths:
                (draft['attachment_paths'] as String).split('|').toList(),
          );

          if (result != null) {
            await _localStorage.markFeedbackAsSynced(draft['id']);
            print('DEBUG FEEDBACK: Draft synced: ${draft['id']}');
          }
        } catch (e) {
          print('Error syncing individual draft: $e');
        }
      }

      print('DEBUG FEEDBACK: Sync complete');
    } catch (e) {
      print('Error syncing pending drafts: $e');
    }
  }

  // =========================================================================
  // FEEDBACK CRUD OPERATIONS
  // =========================================================================

  /// Submit new feedback/comment with attachments
  static Future<Map<String, dynamic>?> submitFeedback({
    required String commentText,
    required String sentiment,
    required List<String> attachmentPaths,
    List<Map<String, dynamic>>? linkedDocuments,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return null;
      }

      if (commentText.isEmpty) {
        print('Error: Comment cannot be empty');
        return null;
      }

      if (commentText.length > 1000) {
        print('Error: Comment exceeds 1000 characters');
        return null;
      }

      print('DEBUG FEEDBACK: Submitting feedback from user: $userId');
      print('DEBUG FEEDBACK: Sentiment: $sentiment');
      print('DEBUG FEEDBACK: Attachments: ${attachmentPaths.length}');
      if (linkedDocuments != null) {
        print('DEBUG FEEDBACK: Linked documents: ${linkedDocuments.length}');
      }

      // Extract document IDs from linked documents
      final linkedDocIds =
          linkedDocuments?.map((d) => d['id'].toString()).toList() ?? [];

      final result = await _supabase
          .from('user_feedback')
          .insert({
            'user_id': userId,
            'comment_text': commentText,
            'sentiment': sentiment,
            'images_count': attachmentPaths.length,
            'attachment_paths': attachmentPaths,
            'linked_document_ids': linkedDocIds,
            'status': 'pending',
          })
          .select()
          .single();

      print(
          'DEBUG FEEDBACK: ✓ Feedback submitted successfully with ID: ${result['id']}');

      // Log activity
      await ActivityService.logFeedbackActivity(
        sentiment: sentiment,
        imageCount: attachmentPaths.length,
      );

      return result;
    } catch (e) {
      print('❌ ERROR submitting feedback: $e');
      print('Error type: ${e.runtimeType}');
      rethrow; // Re-throw so calling code can handle it
    }
  }

  /// Get user's feedback history
  static Future<List<Map<String, dynamic>>> getUserFeedbackHistory() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return [];
      }

      print('DEBUG FEEDBACK: Fetching feedback for user: $userId');

      final result = await _supabase
          .from('user_feedback')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      print('DEBUG FEEDBACK: Retrieved ${result.length} feedback records');

      // Enrich feedback records with linked document details
      final enrichedResult = <Map<String, dynamic>>[];
      for (var feedback in result) {
        final linkedDocIds =
            feedback['linked_document_ids'] as List<dynamic>? ?? [];

        // Fetch actual document data for each linked document ID
        final linkedDocs = <Map<String, dynamic>>[];
        for (var docId in linkedDocIds) {
          try {
            final docData = await _supabase
                .from('business_documents')
                .select()
                .eq('id', docId.toString())
                .maybeSingle();

            if (docData != null) {
              linkedDocs.add(Map<String, dynamic>.from(docData));
            }
          } catch (e) {
            print('DEBUG FEEDBACK: Error fetching document $docId: $e');
          }
        }

        // Add linked documents to feedback record
        feedback['linked_documents'] = linkedDocs;
        enrichedResult.add(feedback);
      }

      return enrichedResult;
    } catch (e) {
      print('Error fetching feedback history: $e');
      return [];
    }
  }

  /// Upload feedback attachment image to storage
  static Future<String?> uploadFeedbackImage({
    required String fileName,
    required Uint8List fileBytes,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return null;
      }

      // Create unique path: feedback/$userId/$timestamp_filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      const folder = 'feedback';
      final storagePath = '$folder/$userId/${timestamp}_$fileName';

      print('Uploading feedback image to: $storagePath');

      await _supabase.storage
          .from('documents')
          .uploadBinary(storagePath, fileBytes);

      print('Feedback image uploaded successfully');
      return storagePath;
    } catch (e) {
      print('Error uploading feedback image: $e');
      return null;
    }
  }

  /// Get public URL for feedback image
  static String? getFeedbackImageUrl(String storagePath) {
    try {
      final url = _supabase.storage.from('documents').getPublicUrl(storagePath);
      print('Generated feedback image URL: $url');
      return url;
    } catch (e) {
      print('Error getting feedback image URL: $e');
      return null;
    }
  }

  /// Delete feedback record
  static Future<bool> deleteFeedback(String feedbackId) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return false;
      }

      print('DEBUG FEEDBACK: Deleting feedback: $feedbackId');

      await _supabase
          .from('user_feedback')
          .delete()
          .eq('id', feedbackId)
          .eq('user_id', userId);

      print('DEBUG FEEDBACK: ✓ Feedback deleted successfully');
      return true;
    } catch (e) {
      print('Error deleting feedback: $e');
      return false;
    }
  }

  /// Get feedback count by sentiment
  static Future<Map<String, int>> getFeedbackStats() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return {};

      final result = await _supabase
          .from('user_feedback')
          .select('sentiment')
          .eq('user_id', userId);

      Map<String, int> stats = {
        'complaint': 0,
        'query': 0,
        'suggestion': 0,
        'general': 0,
      };

      for (var item in result) {
        final sentiment = item['sentiment'] as String;
        stats[sentiment] = (stats[sentiment] ?? 0) + 1;
      }

      return stats;
    } catch (e) {
      print('Error getting feedback stats: $e');
      return {};
    }
  }

  /// Get status badge color
  static Color getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFFFA726); // Orange
      case 'reviewed':
        return const Color(0xFF42A5F5); // Blue
      case 'resolved':
        return const Color(0xFF66BB6A); // Green
      default:
        return const Color(0xFF90A4AE); // Grey
    }
  }

  /// Get issue category display label (professional B2B terminology)
  static String getIssueCategoryLabel(String sentiment) {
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

  /// Get sentiment icon
  static IconData getSentimentIcon(String sentiment) {
    switch (sentiment.toLowerCase()) {
      case 'complaint':
        return Icons.bug_report_outlined; // Bug for complaint
      case 'query':
        return Icons.support_agent_outlined; // Support for query
      case 'suggestion':
        return Icons.lightbulb_outline; // Improvement for suggestion
      case 'general':
        return Icons.assignment_outlined; // General issue
      default:
        return Icons.comment;
    }
  }

  /// Get sentiment color
  static Color getSentimentColor(String sentiment) {
    switch (sentiment.toLowerCase()) {
      case 'complaint':
        return const Color(0xFFE53935); // Red for bugs
      case 'query':
        return const Color(0xFF1E88E5); // Blue for support
      case 'suggestion':
        return const Color(0xFFFFB300); // Amber for improvements
      case 'general':
        return const Color(0xFF43A047); // Green for general
      default:
        return const Color(0xFF616161); // Grey
    }
  }
}
