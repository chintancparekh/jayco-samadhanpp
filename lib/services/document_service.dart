import 'dart:convert' show jsonEncode;
import 'dart:io';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';
import 'notification_service.dart';

class DocumentService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  // Upload a document using Supabase Storage
  static Future<bool> uploadDocument({
    File? file,
    Uint8List? fileBytes,
    required String fileName,
    required String documentType,
    required String userEmail,
    String? folderId,
    String sourceType = 'upload',
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('ERROR: No authenticated user');
        return false;
      }

      // Validate inputs
      if (fileName.isEmpty || documentType.isEmpty) {
        print('ERROR: Invalid fileName or documentType');
        return false;
      }

      // Generate unique file path for Supabase Storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = '${timestamp}_$fileName';
      final storagePath = '$userId/$uniqueFileName';

      print('DEBUG UPLOAD: Starting upload for file: $fileName');
      print('DEBUG UPLOAD: Storage path: $storagePath');

      try {
        int fileSize = 0;

        if (fileBytes != null) {
          // Upload using bytes (works on web and mobile)
          print('DEBUG UPLOAD: Uploading ${fileBytes.length} bytes');
          await _supabase.storage.from('documents').uploadBinary(
                storagePath,
                fileBytes,
              );
          fileSize = fileBytes.length;
        } else if (file != null) {
          // Mobile upload using File
          fileSize = await file.length();
          print('DEBUG UPLOAD: Uploading file of size: $fileSize bytes');
          await _supabase.storage.from('documents').upload(
                storagePath,
                file,
              );
        } else {
          print('ERROR: No file or bytes provided');
          return false;
        }

        print(
            'DEBUG UPLOAD: ✓ Upload to storage successful. File size: $fileSize bytes');

        // Save document metadata to local storage (backward compatibility)
        try {
          await _saveDocumentMetadata(
            userId: userId,
            fileName: fileName,
            documentType: documentType,
            storagePath: storagePath,
            fileSize: fileSize,
          );
          print('DEBUG UPLOAD: ✓ Local metadata saved');
        } catch (e) {
          print('WARNING: Error saving local metadata: $e');
          // Continue even if local save fails
        }

        // Save document to Supabase database with enhanced tracking
        try {
          await _saveToDatabaseWithTracking(
            userId: userId,
            fileName: fileName,
            documentType: documentType,
            storagePath: storagePath,
            fileSize: fileSize,
            folderId: folderId,
            sourceType: sourceType,
          );
          print('DEBUG UPLOAD: ✓ Database record created successfully');
        } catch (dbError) {
          print('ERROR: Failed to save to database: $dbError');
          // If database save fails, try to delete the uploaded file
          try {
            await _supabase.storage.from('documents').remove([storagePath]);
            print('DEBUG UPLOAD: Cleaned up orphaned storage file');
          } catch (cleanupError) {
            print('ERROR: Failed to cleanup storage: $cleanupError');
          }
          return false;
        }

        print('DEBUG UPLOAD: ✓ Document upload completed successfully');

        // Send notification
        final notificationService = NotificationService();
        await notificationService.notifyDocumentUploaded(fileName);

        return true;
      } catch (storageError) {
        print('ERROR: Storage upload failed: $storageError');
        print('ERROR TYPE: ${storageError.runtimeType}');
        return false;
      }
    } catch (e) {
      print('ERROR: Unexpected error during upload: $e');
      print('ERROR TYPE: ${e.runtimeType}');
      return false;
    }
  }

  // Save document metadata to SharedPreferences
  static Future<void> _saveDocumentMetadata({
    required String userId,
    required String fileName,
    required String documentType,
    required String storagePath,
    required int fileSize,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Get existing documents list
      final List<String> docsList =
          prefs.getStringList('${userId}_documents') ?? [];

      // Create document metadata
      final docMetadata = {
        'file_name': fileName,
        'document_type': documentType,
        'storage_path': storagePath,
        'file_size': fileSize,
        'uploaded_at': DateTime.now().toIso8601String(),
      };

      // Add to list (store as JSON string)
      docsList.add(docMetadata.toString());

      // Save updated list
      await prefs.setStringList('${userId}_documents', docsList);
      print('Document metadata saved to local storage');
    } catch (error) {
      print('Error saving document metadata: $error');
    }
  }

  // Get user documents
  static Future<List<Map<String, dynamic>>> getUserDocuments() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      final prefs = await SharedPreferences.getInstance();
      final docsList = prefs.getStringList('${userId}_documents') ?? [];

      // Parse documents
      List<Map<String, dynamic>> documents = [];
      for (var i = 0; i < docsList.length; i++) {
        documents.add({
          'id': i,
          'file_name': 'Document ${i + 1}',
          'document_type': 'file',
          'uploaded_at': DateTime.now().toIso8601String(),
        });
      }

      return documents;
    } catch (e) {
      print('Error fetching documents: $e');
      return [];
    }
  }

  // Get document download URL
  /// Get MIME type based on file extension
  static String _getMimeType(String fileName) {
    final ext = fileName.toLowerCase().split('.').last;
    final mimeTypes = {
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx':
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'xls': 'application/vnd.ms-excel',
      'xlsx':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'ppt': 'application/vnd.ms-powerpoint',
      'pptx':
          'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'gif': 'image/gif',
      'webp': 'image/webp',
      'txt': 'text/plain',
      'zip': 'application/zip',
      'csv': 'text/csv',
    };
    return mimeTypes[ext] ?? 'application/octet-stream';
  }

  static Future<String?> getDocumentUrl(String storagePath) async {
    try {
      print('DEBUG DOCS: Generating URL for storage path: $storagePath');

      // Use public URL for viewing (avoids browser issues with signed URLs)
      // Public URLs work with Supabase storage when bucket is set to public
      final baseUrl =
          _supabase.storage.from('documents').getPublicUrl(storagePath);

      print('DEBUG DOCS: ✓ Generated public URL for viewing');

      // Check if URL is valid
      if (baseUrl.isEmpty) {
        print('ERROR DOCS: Generated URL is empty');
        return null;
      }

      // Extract file name from path for debugging
      final fileName = storagePath.split('/').last;
      final mimeType = _getMimeType(fileName);

      print('DEBUG DOCS: File: $fileName, MIME type: $mimeType');
      print('DEBUG DOCS: Full URL: $baseUrl');

      // Return URL as-is for viewing (no download parameter)
      // Browser will handle based on file type
      return baseUrl;
    } catch (e) {
      print('ERROR DOCS: Failed to generate document URL: $e');
      return null;
    }
  }

  // =========================================================================
  // ENHANCED DATABASE TRACKING METHODS
  // =========================================================================

  /// Save document to database with enhanced tracking
  static Future<void> _saveToDatabaseWithTracking({
    required String userId,
    required String fileName,
    required String documentType,
    required String storagePath,
    required int fileSize,
    String? folderId,
    String sourceType = 'upload',
  }) async {
    try {
      print('DEBUG UPLOAD: Saving document to database...');

      final result = await _supabase.from('business_documents').insert({
        'user_id': userId,
        'file_name': fileName,
        'document_type': documentType,
        'storage_path': storagePath,
        'file_size': fileSize,
        'folder_id': folderId,
        'source_type': sourceType,
        'uploaded_at': DateTime.now().toIso8601String(),
      });

      print('DEBUG UPLOAD: ✓ Document inserted: ${result}');
      print('DEBUG UPLOAD: Document tracked in database successfully');
    } catch (e) {
      print('ERROR: Error saving to database: $e');
      print('ERROR TYPE: ${e.runtimeType}');
      rethrow; // Propagate error to prevent data inconsistency
    }
  }

  /// Get user documents with folder hierarchy (with retry logic)
  static Future<List<Map<String, dynamic>>> getUserDocumentsWithFolders(
      {String? folderId, int maxRetries = 3}) async {
    for (int attempt = 0; attempt < maxRetries; attempt++) {
      try {
        final userId = AuthService.getCurrentUserId();
        if (userId == null) {
          print('DEBUG LOAD: No authenticated user');
          return [];
        }

        print(
            'DEBUG LOAD: Fetching documents for user: $userId, folderId: $folderId (attempt ${attempt + 1}/$maxRetries)');

        var query =
            _supabase.from('business_documents').select().eq('user_id', userId);

        if (folderId != null) {
          query = query.eq('folder_id', folderId);
        } else {
          query = query.filter('folder_id', 'is', null);
        }

        final documents = await query.order('uploaded_at', ascending: false);
        print('DEBUG LOAD: Retrieved ${documents.length} documents');

        for (var doc in documents) {
          print(
              'DEBUG LOAD: Doc ID: ${doc['id']}, Name: ${doc['file_name']}, StoragePath: ${doc['storage_path']}');
        }

        return List<Map<String, dynamic>>.from(documents);
      } catch (e) {
        print(
            'DEBUG LOAD: ❌ Error fetching documents (attempt ${attempt + 1}): $e');

        // Retry with exponential backoff
        if (attempt < maxRetries - 1) {
          final delayMs = 500 * (attempt + 1);
          print('DEBUG LOAD: Retrying in ${delayMs}ms...');
          await Future.delayed(Duration(milliseconds: delayMs));
        } else {
          print('DEBUG LOAD: All retry attempts failed');
          return [];
        }
      }
    }

    return [];
  }

  /// Get ALL user documents from all folders (for feedback linking) - with retry logic
  static Future<List<Map<String, dynamic>>> getAllUserDocuments(
      {int maxRetries = 3}) async {
    for (int attempt = 0; attempt < maxRetries; attempt++) {
      try {
        final userId = AuthService.getCurrentUserId();
        if (userId == null) {
          print('DEBUG LOAD: No authenticated user');
          return [];
        }

        // Get all documents for this user, regardless of folder
        final documents = await _supabase
            .from('business_documents')
            .select()
            .eq('user_id', userId)
            .order('uploaded_at', ascending: false);

        print(
            'DEBUG LOAD: Retrieved ${documents.length} total documents (all folders)');

        // Get folder names for each document
        final List<Map<String, dynamic>> docsWithFolders = [];

        for (var doc in documents) {
          final folderId = doc['folder_id'];
          String folderName = 'Root';

          if (folderId != null) {
            try {
              final folder = await _supabase
                  .from('document_folders')
                  .select('name')
                  .eq('id', folderId)
                  .maybeSingle();

              if (folder != null) {
                folderName = folder['name'] ?? 'Root';
              }
            } catch (e) {
              print('Error fetching folder name: $e');
            }
          }

          doc['folder_name'] = folderName;
          docsWithFolders.add(doc);
        }

        return docsWithFolders;
      } catch (e) {
        print(
            'DEBUG LOAD: ❌ Error fetching all documents (attempt ${attempt + 1}): $e');

        if (attempt < maxRetries - 1) {
          final delayMs = 500 * (attempt + 1);
          print('DEBUG LOAD: Retrying in ${delayMs}ms...');
          await Future.delayed(Duration(milliseconds: delayMs));
        } else {
          print('DEBUG LOAD: All retry attempts failed');
          return [];
        }
      }
    }

    return [];
  }

  /// Move document to folder
  static Future<bool> moveDocumentToFolder(
    String documentId,
    String? targetFolderId,
  ) async {
    try {
      // Get document name for notification
      final doc = await _supabase
          .from('business_documents')
          .select()
          .eq('id', documentId)
          .maybeSingle();

      final documentName = doc?['file_name'] ?? 'Document';

      // Get folder name for notification
      String folderName = 'folder';
      if (targetFolderId != null) {
        final folder = await _supabase
            .from('document_folders')
            .select('name')
            .eq('id', targetFolderId)
            .maybeSingle();
        folderName = folder?['name'] ?? targetFolderId;
      } else {
        folderName = 'root folder';
      }

      await _supabase.from('business_documents').update({
        'folder_id': targetFolderId,
      }).eq('id', documentId);

      print('Document moved to folder successfully');

      // Send notification
      final notificationService = NotificationService();
      await notificationService.notifyDocumentMoved(documentName, folderName);

      return true;
    } catch (e) {
      print('Error moving document: $e');
      return false;
    }
  }

  /// Rename a document (enhanced with database support)
  static Future<bool> renameDocument(
      dynamic documentId, String newFileName) async {
    try {
      // Convert documentId to string if it's an int
      final docId = documentId.toString();
      print('DEBUG RENAME: Starting rename for document: $docId');

      // Get extension from original file
      final doc = await _supabase
          .from('business_documents')
          .select()
          .eq('id', docId)
          .maybeSingle();

      if (doc == null) {
        print('DEBUG RENAME: Document not found with ID: $docId');
        return false;
      }

      final oldFileName = doc['file_name'] ?? '';
      print('DEBUG RENAME: Old name: $oldFileName, New name: $newFileName');

      final extension =
          oldFileName.contains('.') ? '.${oldFileName.split('.').last}' : '';
      final finalFileName = newFileName.endsWith(extension)
          ? newFileName
          : '$newFileName$extension';

      print('DEBUG RENAME: Final name: $finalFileName');

      // Update in database
      await _supabase.from('business_documents').update({
        'file_name': finalFileName,
      }).eq('id', docId);

      print('DEBUG RENAME: Database updated successfully');

      // Update in local storage (backward compatibility)
      final oldPath = doc['storage_path'] ?? '';
      final prefs = await SharedPreferences.getInstance();
      final userId = AuthService.getCurrentUserId();
      if (userId != null) {
        final docsList = prefs.getStringList('${userId}_documents') ?? [];
        final updatedList = docsList.map((d) {
          if (d.contains(oldPath)) {
            return d.replaceAll(oldFileName, finalFileName);
          }
          return d;
        }).toList();
        await prefs.setStringList('${userId}_documents', updatedList);
        print('DEBUG RENAME: Local storage updated');
      }

      print('DEBUG RENAME: ✓ Document renamed successfully to: $finalFileName');
      return true;
    } catch (e) {
      print('DEBUG RENAME: ❌ Error renaming document: $e');
      print('DEBUG RENAME: Stack trace: $e');
      return false;
    }
  }

  /// Delete document (both from storage and database)
  static Future<bool> deleteDocument(String documentId) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('ERROR DOC: No authenticated user');
        return false;
      }

      print('DEBUG DOC: Deleting document ID: $documentId for user: $userId');

      // Get document info (verify ownership)
      final doc = await _supabase
          .from('business_documents')
          .select()
          .eq('id', documentId)
          .eq('user_id', userId)
          .maybeSingle();

      if (doc == null) {
        print('ERROR DOC: Document not found or does not belong to user');
        return false;
      }

      final storagePath = doc['storage_path'] ?? '';
      print('DEBUG DOC: Storage path to delete: $storagePath');

      // Delete from Supabase Storage FIRST
      if (storagePath.isNotEmpty) {
        try {
          await _supabase.storage.from('documents').remove([storagePath]);
          print('DEBUG DOC: ✓ Deleted from storage successfully');
        } catch (e) {
          print('WARNING DOC: Could not delete from storage: $e');
          // Continue with database deletion even if storage fails
        }
      }

      // Delete from database (RLS policy enforces user ownership)
      print('DEBUG DOC: Executing database delete...');
      await _supabase
          .from('business_documents')
          .delete()
          .eq('id', documentId)
          .eq('user_id', userId);

      print('DEBUG DOC: ✓ Database delete executed');

      // Verify deletion
      await Future.delayed(const Duration(milliseconds: 300));
      final verify = await _supabase
          .from('business_documents')
          .select()
          .eq('id', documentId)
          .maybeSingle();

      if (verify != null) {
        print('ERROR DOC: Document still exists after delete attempt');
        return false;
      }

      print('DEBUG DOC: ✓ Deletion verified - document no longer exists');

      // Delete from local storage
      try {
        final prefs = await SharedPreferences.getInstance();
        final docsList = prefs.getStringList('${userId}_documents') ?? [];
        docsList.removeWhere((d) => d.contains(storagePath));
        await prefs.setStringList('${userId}_documents', docsList);
        print('DEBUG DOC: ✓ Local storage updated');
      } catch (e) {
        print('WARNING DOC: Error updating local storage: $e');
      }

      // If this was a PDF from conversion, delete conversion record with RLS
      try {
        await _supabase
            .from('pdf_conversions')
            .delete()
            .eq('pdf_document_id', documentId)
            .eq('user_id', userId);
        print('DEBUG DOC: ✓ Conversion record deleted if existed');
      } catch (e) {
        print('DEBUG DOC: No conversion record to delete: $e');
      }

      print('DEBUG DOC: ✓ Document deleted successfully and verified');

      // Send notification
      final documentName = doc['file_name'] ?? 'Document';
      final notificationService = NotificationService();
      await notificationService.notifyDocumentDeleted(documentName);

      return true;
    } catch (e) {
      print('Error deleting document: $e');
      return false;
    }
  }

  /// Upload PDF generated from images
  static Future<Map<String, dynamic>?> uploadGeneratedPdf({
    required Uint8List pdfBytes,
    required String fileName,
    required String documentType,
    required List<String> sourceDocumentIds,
    String? folderId,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return null;
      }

      // Upload PDF to storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      const fileExtension = 'pdf';
      final uniqueFileName = '${timestamp}_pdf.$fileExtension';
      final storagePath = '$userId/$uniqueFileName';

      print('Uploading generated PDF to Supabase Storage: $storagePath');

      await _supabase.storage
          .from('documents')
          .uploadBinary(storagePath, pdfBytes);
      print('PDF upload successful');

      // Save to database
      final result = await _supabase
          .from('business_documents')
          .insert({
            'user_id': userId,
            'file_name': fileName,
            'document_type': documentType,
            'storage_path': storagePath,
            'file_size': pdfBytes.length,
            'folder_id': folderId,
            'source_type': 'pdf_conversion',
            'is_pdf_converted': true,
            'source_document_ids': jsonEncode(sourceDocumentIds),
            'uploaded_at': DateTime.now().toIso8601String(),
          })
          .select()
          .single();

      // Save PDF conversion record
      await _supabase.from('pdf_conversions').insert({
        'user_id': userId,
        'source_document_ids': jsonEncode(sourceDocumentIds),
        'pdf_document_id': result['id'],
        'conversion_type': 'images_to_pdf',
      });

      print('PDF tracked in database successfully');
      return result;
    } catch (e) {
      print('Error uploading generated PDF: $e');
      return null;
    }
  }

  /// Get document count in folder
  static Future<int> getDocumentCountInFolder(String? folderId) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return 0;

      var query = _supabase
          .from('business_documents')
          .select('id')
          .eq('user_id', userId);

      if (folderId != null) {
        query = query.eq('folder_id', folderId);
      } else {
        query = query.filter('folder_id', 'is', null);
      }

      final response = await query;
      return response.length;
    } catch (e) {
      print('Error getting document count: $e');
      return 0;
    }
  }

  /// Get documents by source type (upload, camera, gallery, pdf_conversion, etc.)
  static Future<List<Map<String, dynamic>>> getDocumentsBySourceType(
    String sourceType,
  ) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('user_id', userId)
          .eq('source_type', sourceType)
          .order('uploaded_at', ascending: false);

      return List<Map<String, dynamic>>.from(documents);
    } catch (e) {
      print('Error fetching documents by source type: $e');
      return [];
    }
  }

  /// Get all PDFs generated from images
  static Future<List<Map<String, dynamic>>> getGeneratedPdfs() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('user_id', userId)
          .eq('is_pdf_converted', true)
          .order('uploaded_at', ascending: false);

      return List<Map<String, dynamic>>.from(documents);
    } catch (e) {
      print('Error fetching generated PDFs: $e');
      return [];
    }
  }

  /// Get details of PDF conversion (source images)
  static Future<Map<String, dynamic>?> getPdfConversionDetails(
    String pdfDocumentId,
  ) async {
    try {
      final result = await _supabase
          .from('pdf_conversions')
          .select()
          .eq('pdf_document_id', pdfDocumentId)
          .maybeSingle();

      return result;
    } catch (e) {
      print('Error fetching PDF conversion details: $e');
      return null;
    }
  }

  /// Search documents by file name
  static Future<List<Map<String, dynamic>>> searchDocuments(
    String searchQuery,
  ) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('user_id', userId)
          .ilike('file_name', '%$searchQuery%')
          .order('uploaded_at', ascending: false);

      return List<Map<String, dynamic>>.from(documents);
    } catch (e) {
      print('Error searching documents: $e');
      return [];
    }
  }

  /// Get documents uploaded today
  static Future<List<Map<String, dynamic>>> getTodayDocuments() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      final today = DateTime.now();
      final startOfDay =
          DateTime(today.year, today.month, today.day).toIso8601String();
      final endOfDay = DateTime(today.year, today.month, today.day, 23, 59, 59)
          .toIso8601String();

      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('user_id', userId)
          .gte('uploaded_at', startOfDay)
          .lte('uploaded_at', endOfDay)
          .order('uploaded_at', ascending: false);

      return List<Map<String, dynamic>>.from(documents);
    } catch (e) {
      print('Error fetching today documents: $e');
      return [];
    }
  }
}
