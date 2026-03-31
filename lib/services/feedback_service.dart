import 'dart:typed_data';
import 'dart:convert' show jsonDecode;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'local_storage_service.dart';
import 'activity_service.dart';
import 'auth_service.dart';
import 'notification_service.dart';

class FeedbackService {
  static final _supabase = Supabase.instance.client;
  static final _localStorage = LocalStorageService();

  // =========================================================================
  // KEYWORD EXTRACTION
  // =========================================================================

  /// Common words to exclude from keyword extraction
  static const Set<String> _commonWords = {
    'the',
    'a',
    'an',
    'and',
    'or',
    'but',
    'in',
    'on',
    'at',
    'to',
    'for',
    'of',
    'with',
    'by',
    'from',
    'up',
    'about',
    'into',
    'through',
    'during',
    'is',
    'are',
    'was',
    'were',
    'be',
    'have',
    'has',
    'had',
    'do',
    'does',
    'did',
    'will',
    'would',
    'should',
    'could',
    'may',
    'might',
    'can',
    'this',
    'that',
    'these',
    'those',
    'i',
    'you',
    'he',
    'she',
    'it',
    'we',
    'they',
    'what',
    'which',
    'who',
    'when',
    'where',
    'why',
    'how',
    'all',
    'each',
    'every',
    'both',
    'few',
    'more',
    'most',
    'other',
    'some',
    'such',
    'no',
    'nor',
    'not',
    'only',
    'same',
    'so',
    'than',
    'too',
    'very',
    'just',
    'as',
    'if',
    'then',
    'because',
    'now',
    'here',
    'there',
    'am',
    'being'
  };

  /// Extract keywords from text (words longer than 3 chars, excluding common words)
  static List<String> _extractKeywordsFromText(String text) {
    if (text.isEmpty) return [];

    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^\w\s]'), '') // Remove special characters
        .split(RegExp(r'\s+')) // Split by whitespace
        .where((word) => word.length > 3 && !_commonWords.contains(word))
        .toSet() // Remove duplicates
        .toList();
  }

  /// Extract keywords from file names
  static List<String> _extractKeywordsFromFileName(String fileName) {
    if (fileName.isEmpty) return [];

    // Remove extension and extract keywords
    final nameWithoutExt = fileName.replaceAll(RegExp(r'\.[^.]+$'), '');
    return _extractKeywordsFromText(nameWithoutExt);
  }

  /// Extract all keywords from feedback submission
  static List<String> extractAllKeywords({
    required String commentText,
    required List<String> attachmentPaths,
    required List<Map<String, dynamic>>? linkedDocuments,
  }) {
    final allKeywords = <String>{};

    // Extract from comment
    allKeywords.addAll(_extractKeywordsFromText(commentText));

    // Extract from image file names
    for (final path in attachmentPaths) {
      final fileName = path.split('/').last;
      allKeywords.addAll(_extractKeywordsFromFileName(fileName));
    }

    // Extract from linked document names
    if (linkedDocuments != null) {
      for (final doc in linkedDocuments) {
        final docName = doc['file_name'] as String?;
        if (docName != null) {
          allKeywords.addAll(_extractKeywordsFromFileName(docName));
        }
      }
    }

    return allKeywords.toList()..sort();
  }

  // =========================================================================
  // OFFLINE DRAFT SUPPORT
  // =========================================================================

  /// Save feedback as draft locally (offline support)
  static Future<String> saveFeedbackDraft({
    required String commentText,
    required String sentiment,
    required List<String> attachmentPaths,
    List<Map<String, dynamic>>? linkedDocuments,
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
        linkedDocuments: linkedDocuments,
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
          // Convert old sentiment values to new database-compatible values
          String sentiment = draft['sentiment'] ?? 'general';
          if (sentiment == 'service_issue' || sentiment == 'product_delay') {
            sentiment = 'complaint'; // Map old issue types to complaint
          } else if (sentiment == 'random_issue') {
            sentiment = 'general'; // Map random issue to general
          }

          // Restore linked documents if they were saved
          List<Map<String, dynamic>>? linkedDocuments;
          final linkedDocsJson = draft['linked_documents'];
          if (linkedDocsJson != null && (linkedDocsJson as String).isNotEmpty) {
            try {
              linkedDocuments = List<Map<String, dynamic>>.from(
                jsonDecode(linkedDocsJson) as List,
              );
            } catch (e) {
              print('Error decoding linked documents: $e');
            }
          }

          final result = await submitFeedback(
            commentText: draft['comment_text'],
            sentiment: sentiment,
            attachmentPaths:
                (draft['attachment_paths'] as String).split('|').toList(),
            linkedDocuments: linkedDocuments,
          );

          if (result != null) {
            await _localStorage.markFeedbackAsSynced(draft['id']);
            print('DEBUG FEEDBACK: Draft synced: ${draft['id']}');
          } else {
            print(
                'ERROR FEEDBACK: Sync returned null for draft: ${draft['id']}');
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

      // Extract keywords automatically from comment, attachments, and document names
      // (stored locally for filtering, not in database)
      final keywords = extractAllKeywords(
        commentText: commentText,
        attachmentPaths: attachmentPaths,
        linkedDocuments: linkedDocuments,
      );
      print('DEBUG FEEDBACK: Extracted keywords: $keywords');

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

      // Send notification
      final notificationService = NotificationService();
      await notificationService.notifyFeedbackSubmitted(sentiment);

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

      // Enrich feedback records with linked document details and keywords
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

        // Extract keywords dynamically for searching
        final attachmentPaths =
            List<String>.from(feedback['attachment_paths'] ?? []);
        final keywords = extractAllKeywords(
          commentText: feedback['comment_text'] ?? '',
          attachmentPaths: attachmentPaths,
          linkedDocuments: linkedDocs.isEmpty ? null : linkedDocs,
        );
        feedback['keywords'] = keywords;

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

      print('DEBUG UPLOAD: Uploading feedback image to: $storagePath');

      await _supabase.storage
          .from('documents')
          .uploadBinary(storagePath, fileBytes);

      print('DEBUG UPLOAD: Image uploaded successfully');

      // Return full PUBLIC URL instead of just the storage path
      try {
        final publicUrl =
            _supabase.storage.from('documents').getPublicUrl(storagePath);
        print('DEBUG UPLOAD: Generated public URL: $publicUrl');
        return publicUrl;
      } catch (e) {
        print('DEBUG UPLOAD: Error generating public URL: $e');
        // URL generation failed, return null and let fallback handle it
        return null;
      }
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
        print('ERROR FEEDBACK: No authenticated user');
        return false;
      }

      print('DEBUG FEEDBACK: Deleting feedback: $feedbackId for user: $userId');

      // First verify the feedback exists and belongs to the user
      final feedbackData = await _supabase
          .from('user_feedback')
          .select()
          .eq('id', feedbackId)
          .maybeSingle();

      if (feedbackData == null) {
        print('ERROR FEEDBACK: Feedback not found');
        return false;
      }

      // Verify it belongs to the current user
      if (feedbackData['user_id'] != userId) {
        print('ERROR FEEDBACK: Feedback does not belong to current user');
        return false;
      }

      // Delete by ID with user_id filter (RLS policy requirement)
      print('DEBUG FEEDBACK: Executing delete...');
      await _supabase
          .from('user_feedback')
          .delete()
          .eq('id', feedbackId)
          .eq('user_id', userId);

      print('DEBUG FEEDBACK: Delete query executed');

      // Verify deletion with longer delay
      await Future.delayed(const Duration(milliseconds: 500));

      // Check if deleted
      final verifyDelete = await _supabase
          .from('user_feedback')
          .select()
          .eq('id', feedbackId)
          .maybeSingle();

      if (verifyDelete == null) {
        print('DEBUG FEEDBACK: ✓ Feedback deleted successfully and verified');
        final notificationService = NotificationService();
        await notificationService.notifyFeedbackDeleted();
        return true;
      } else {
        print('ERROR FEEDBACK: Feedback still exists after delete');
        return false;
      }
    } catch (e) {
      print('ERROR FEEDBACK: Exception during deletion: $e');
      print('ERROR FEEDBACK TYPE: ${e.runtimeType}');
      return false;
    }
  }

  /// Update feedback status (pending, resolved, closed)
  static Future<bool> updateFeedbackStatus(
      String feedbackId, String newStatus) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return false;
      }

      print(
          'DEBUG FEEDBACK: Updating feedback $feedbackId to status: $newStatus');

      // Verify feedback exists and belongs to user
      final feedbackData = await _supabase
          .from('user_feedback')
          .select()
          .eq('id', feedbackId)
          .eq('user_id', userId)
          .maybeSingle();

      if (feedbackData == null) {
        print('DEBUG FEEDBACK: Feedback not found');
        return false;
      }

      // Update the status
      await _supabase
          .from('user_feedback')
          .update({
            'status': newStatus,
            'updated_at': DateTime.now().toIso8601String()
          })
          .eq('id', feedbackId)
          .eq('user_id', userId);

      // Verify the update
      final verifyUpdate = await _supabase
          .from('user_feedback')
          .select()
          .eq('id', feedbackId)
          .maybeSingle();

      if (verifyUpdate != null && verifyUpdate['status'] == newStatus) {
        print('DEBUG FEEDBACK: ✓ Status updated successfully and verified');

        // Send notification
        final notificationService = NotificationService();
        await notificationService.notifyFeedbackStatusChanged(newStatus);

        return true;
      } else {
        print('DEBUG FEEDBACK: ❌ Status update failed or not verified');
        return false;
      }
    } catch (e) {
      print('Error updating feedback status: $e');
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
        return 'Report Issue';
      case 'query':
        return 'Question/Query';
      case 'suggestion':
        return 'Suggestion';
      case 'general':
        return 'General Feedback';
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
