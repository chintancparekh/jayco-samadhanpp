import 'dart:convert' show jsonEncode;
import 'dart:io';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';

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
        print('Error: No authenticated user');
        return false;
      }

      // Generate unique file path for Supabase Storage
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final uniqueFileName = '${timestamp}_$fileName';
      final storagePath = '$userId/$uniqueFileName';

      print('Uploading file to Supabase Storage: $storagePath');

      try {
        int fileSize;

        if (fileBytes != null) {
          // Upload using bytes (works on web and mobile)
          await _supabase.storage.from('documents').uploadBinary(
                storagePath,
                fileBytes,
              );
          fileSize = fileBytes.length;
        } else if (file != null) {
          // Mobile upload using File
          await _supabase.storage.from('documents').upload(
                storagePath,
                file,
              );
          fileSize = await file.length();
        } else {
          print('Error: No file or bytes provided');
          return false;
        }

        print('Upload successful. File size: $fileSize bytes');

        // Save document metadata to local storage (backward compatibility)
        await _saveDocumentMetadata(
          userId: userId,
          fileName: fileName,
          documentType: documentType,
          storagePath: storagePath,
          fileSize: fileSize,
        );

        // Save document to Supabase database with enhanced tracking
        await _saveToDatabaseWithTracking(
          userId: userId,
          fileName: fileName,
          documentType: documentType,
          storagePath: storagePath,
          fileSize: fileSize,
          folderId: folderId,
          sourceType: sourceType,
        );

        print('Document metadata saved successfully');
        return true;
      } catch (storageError) {
        print('Storage upload error: $storageError');
        rethrow;
      }
    } catch (e) {
      print('Error uploading document: $e');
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
  static Future<String?> getDocumentUrl(String storagePath) async {
    try {
      final downloadUrl =
          _supabase.storage.from('documents').getPublicUrl(storagePath);
      print('Generated download URL: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Error getting document URL: $e');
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
      await _supabase.from('business_documents').insert({
        'user_id': userId,
        'file_name': fileName,
        'document_type': documentType,
        'storage_path': storagePath,
        'file_size': fileSize,
        'folder_id': folderId,
        'source_type': sourceType,
        'uploaded_at': DateTime.now().toIso8601String(),
      });

      print('Document tracked in database successfully');
    } catch (e) {
      print('Error saving to database: $e');
      rethrow; // Propagate error to prevent data inconsistency
    }
  }

  /// Get user documents with folder hierarchy
  static Future<List<Map<String, dynamic>>> getUserDocumentsWithFolders(
      {String? folderId}) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('DEBUG LOAD: No authenticated user');
        return [];
      }

      print(
          'DEBUG LOAD: Fetching documents for user: $userId, folderId: $folderId');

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
      print('DEBUG LOAD: ❌ Error fetching documents from database: $e');
      rethrow;
    }
  }

  /// Get ALL user documents from all folders (for feedback linking)
  static Future<List<Map<String, dynamic>>> getAllUserDocuments() async {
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
                .select('folder_name')
                .eq('id', folderId)
                .maybeSingle();

            if (folder != null) {
              folderName = folder['folder_name'] ?? 'Root';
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
      print('DEBUG LOAD: ❌ Error fetching all documents: $e');
      return [];
    }
  }

  /// Move document to folder
  static Future<bool> moveDocumentToFolder(
    String documentId,
    String? targetFolderId,
  ) async {
    try {
      await _supabase.from('business_documents').update({
        'folder_id': targetFolderId,
      }).eq('id', documentId);

      print('Document moved to folder successfully');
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
      if (userId == null) return false;

      // Get document info
      final doc = await _supabase
          .from('business_documents')
          .select()
          .eq('id', documentId)
          .maybeSingle();

      if (doc == null) {
        print('Document not found');
        return false;
      }

      final storagePath = doc['storage_path'] ?? '';

      // Delete from Supabase Storage
      if (storagePath.isNotEmpty) {
        try {
          await _supabase.storage.from('documents').remove([storagePath]);
        } catch (e) {
          print('Warning: Could not delete from storage: $e');
        }
      }

      // Delete from database
      await _supabase.from('business_documents').delete().eq('id', documentId);

      // Delete from local storage
      final prefs = await SharedPreferences.getInstance();
      final docsList = prefs.getStringList('${userId}_documents') ?? [];
      docsList.removeWhere((d) => d.contains(storagePath));
      await prefs.setStringList('${userId}_documents', docsList);

      // If this was a PDF from conversion, delete conversion record
      await _supabase
          .from('pdf_conversions')
          .delete()
          .eq('pdf_document_id', documentId);

      print('Document deleted successfully');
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
