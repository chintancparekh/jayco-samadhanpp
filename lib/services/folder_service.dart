import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';
import 'notification_service.dart';

class FolderService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  /// Create a new folder
  static Future<Map<String, dynamic>?> createFolder({
    required String name,
    String? parentFolderId,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('Error: No authenticated user');
        return null;
      }

      // Validate folder name
      if (name.trim().isEmpty) {
        print('Error: Folder name cannot be empty');
        return null;
      }

      // Check for duplicate folder name at same level
      final response = await _supabase
          .from('document_folders')
          .select()
          .eq('user_id', userId)
          .eq('name', name.trim())
          .maybeSingle();

      if (response != null && response['parent_folder_id'] == parentFolderId) {
        print('Error: Folder with this name already exists at this level');
        return null;
      }

      // Create folder
      final result = await _supabase
          .from('document_folders')
          .insert({
            'user_id': userId,
            'name': name.trim(),
            'parent_folder_id': parentFolderId,
          })
          .select()
          .single();

      print('Folder created successfully: ${result['id']}');

      // Send notification
      final notificationService = NotificationService();
      await notificationService.notifySuccess(
        'Folder Created',
        '"${result['name']}" has been created',
      );

      return result;
    } catch (e) {
      print('Error creating folder: $e');
      return null;
    }
  }

  /// Get all folders for current user (with retry logic)
  static Future<List<Map<String, dynamic>>> getUserFolders({
    String? parentFolderId,
    int maxRetries = 3,
  }) async {
    for (int attempt = 0; attempt < maxRetries; attempt++) {
      try {
        final userId = AuthService.getCurrentUserId();
        if (userId == null) {
          print('DEBUG FOLDERS: No authenticated user');
          return [];
        }

        print(
            'DEBUG FOLDERS: Fetching folders (attempt ${attempt + 1}/$maxRetries)');

        var query =
            _supabase.from('document_folders').select().eq('user_id', userId);

        if (parentFolderId != null) {
          query = query.eq('parent_folder_id', parentFolderId);
        } else {
          query = query.filter('parent_folder_id', 'is', null);
        }

        final folders = await query.order('name', ascending: true);
        print('DEBUG FOLDERS: Retrieved ${folders.length} folders');
        return List<Map<String, dynamic>>.from(folders);
      } catch (e) {
        print(
            'DEBUG FOLDERS: ❌ Error fetching folders (attempt ${attempt + 1}): $e');

        if (attempt < maxRetries - 1) {
          final delayMs = 500 * (attempt + 1);
          print('DEBUG FOLDERS: Retrying in ${delayMs}ms...');
          await Future.delayed(Duration(milliseconds: delayMs));
        } else {
          print('DEBUG FOLDERS: All retry attempts failed');
          return [];
        }
      }
    }

    return [];
  }

  /// Get all folders for current user (flat list, all levels) - with retry logic
  /// Used for move document dialog to show ALL available folders
  static Future<List<Map<String, dynamic>>> getAllUserFolders(
      {int maxRetries = 3}) async {
    for (int attempt = 0; attempt < maxRetries; attempt++) {
      try {
        final userId = AuthService.getCurrentUserId();
        if (userId == null) {
          print('DEBUG FOLDERS: No authenticated user');
          return [];
        }

        print(
            'DEBUG FOLDERS: Fetching all folders (attempt ${attempt + 1}/$maxRetries)');

        // Get ALL folders for this user, regardless of parent
        final folders = await _supabase
            .from('document_folders')
            .select()
            .eq('user_id', userId)
            .order('name', ascending: true);

        print(
            'DEBUG FOLDERS: Retrieved ${folders.length} total folders for user: $userId');
        for (var folder in folders) {
          print(
              'DEBUG FOLDERS: Folder - ID: ${folder['id']}, Name: ${folder['name']}, Parent: ${folder['parent_folder_id']}');
        }

        return List<Map<String, dynamic>>.from(folders);
      } catch (e) {
        print(
            'DEBUG FOLDERS: ❌ Error fetching all folders (attempt ${attempt + 1}): $e');

        if (attempt < maxRetries - 1) {
          final delayMs = 500 * (attempt + 1);
          print('DEBUG FOLDERS: Retrying in ${delayMs}ms...');
          await Future.delayed(Duration(milliseconds: delayMs));
        } else {
          print('DEBUG FOLDERS: All retry attempts failed');
          return [];
        }
      }
    }

    return [];
  }

  /// Get folder hierarchy as a tree structure
  static Future<List<Map<String, dynamic>>> getFolderTree() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      // Get root folders
      final folders = await _supabase
          .from('document_folders')
          .select()
          .eq('user_id', userId)
          .filter('parent_folder_id', 'is', null)
          .order('name', ascending: true);

      // For each folder, recursively get children
      List<Map<String, dynamic>> tree = [];
      for (var folder in folders) {
        tree.add(await _buildFolderTree(folder));
      }

      return tree;
    } catch (e) {
      print('Error fetching folder tree: $e');
      return [];
    }
  }

  /// Build folder tree recursively
  static Future<Map<String, dynamic>> _buildFolderTree(
    Map<String, dynamic> folder,
  ) async {
    try {
      // Get subfolders
      final children = await getUserFolders(parentFolderId: folder['id']);
      List<Map<String, dynamic>> childTree = [];
      for (var child in children) {
        childTree.add(await _buildFolderTree(child));
      }

      folder['children'] = childTree;
      return folder;
    } catch (e) {
      print('Error building folder tree: $e');
      folder['children'] = [];
      return folder;
    }
  }

  /// Get folder by ID with parent info
  static Future<Map<String, dynamic>?> getFolderById(String folderId) async {
    try {
      final result = await _supabase
          .from('document_folders')
          .select()
          .eq('id', folderId)
          .maybeSingle();

      return result;
    } catch (e) {
      print('Error fetching folder: $e');
      return null;
    }
  }

  /// Get folder breadcrumb path (e.g., "Documents > Q4 2024 > Invoices")
  static Future<String> getFolderBreadcrumb(String? folderId) async {
    try {
      if (folderId == null) return 'Root';

      List<String> path = [];
      String? currentId = folderId;

      while (currentId != null) {
        final folder = await getFolderById(currentId);
        if (folder != null) {
          path.insert(0, folder['name']);
          currentId = folder['parent_folder_id'];
        } else {
          break;
        }
      }

      return path.isNotEmpty ? path.join(' / ') : 'Root';
    } catch (e) {
      print('Error getting folder breadcrumb: $e');
      return 'Root';
    }
  }

  /// Rename folder
  static Future<bool> renameFolder(String folderId, String newName) async {
    try {
      if (newName.trim().isEmpty) {
        print('Error: Folder name cannot be empty');
        return false;
      }

      // Get folder details
      final folder = await getFolderById(folderId);
      if (folder == null) {
        print('Error: Folder not found');
        return false;
      }

      // Check for duplicate at same level
      final existing = await _supabase
          .from('document_folders')
          .select()
          .eq('user_id', folder['user_id'])
          .eq('name', newName.trim())
          .eq('parent_folder_id', folder['parent_folder_id'] ?? '')
          .neq('id', folderId);

      if (existing.isNotEmpty) {
        print('Error: Another folder with this name exists at this level');
        return false;
      }

      // Update folder name
      await _supabase.from('document_folders').update({
        'name': newName.trim(),
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', folderId);

      print('Folder renamed successfully');
      return true;
    } catch (e) {
      print('Error renaming folder: $e');
      return false;
    }
  }

  /// Move folder to another parent
  static Future<bool> moveFolder(
    String folderId,
    String? newParentId,
  ) async {
    try {
      // Prevent circular references (folder cannot be its own parent)
      if (folderId == newParentId) {
        print('Error: Cannot move folder to itself');
        return false;
      }

      // Check if newParentId is a descendant of folderId (prevent cycles)
      if (newParentId != null) {
        final isDescendant = await _isDescendant(folderId, newParentId);
        if (isDescendant) {
          print('Error: Cannot move folder to its own descendant');
          return false;
        }
      }

      await _supabase.from('document_folders').update({
        'parent_folder_id': newParentId,
        'updated_at': DateTime.now().toIso8601String(),
      }).eq('id', folderId);

      print('Folder moved successfully');
      return true;
    } catch (e) {
      print('Error moving folder: $e');
      return false;
    }
  }

  /// Check if targetId is a descendant of parentId
  static Future<bool> _isDescendant(String parentId, String targetId) async {
    try {
      String? currentId = targetId;
      while (currentId != null) {
        if (currentId == parentId) return true;
        final folder = await getFolderById(currentId);
        currentId = folder?['parent_folder_id'];
      }
      return false;
    } catch (e) {
      print('Error checking descendants: $e');
      return false;
    }
  }

  /// Delete folder (only if empty)
  static Future<bool> deleteFolder(String folderId) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('ERROR FOLDER: No authenticated user');
        return false;
      }

      print('DEBUG FOLDER: Deleting folder: $folderId for user: $userId');

      // Verify folder ownership
      final folder = await _supabase
          .from('document_folders')
          .select()
          .eq('id', folderId)
          .eq('user_id', userId)
          .maybeSingle();

      if (folder == null) {
        print('ERROR FOLDER: Folder not found or does not belong to user');
        return false;
      }

      // Delete the folder (RLS policy enforces user ownership)
      await _supabase
          .from('document_folders')
          .delete()
          .eq('id', folderId)
          .eq('user_id', userId);

      print('DEBUG FOLDER: ✓ Folder deleted from database');

      // Verify deletion
      await Future.delayed(const Duration(milliseconds: 300));
      final verify = await _supabase
          .from('document_folders')
          .select()
          .eq('id', folderId)
          .maybeSingle();

      if (verify != null) {
        print('ERROR FOLDER: Folder still exists after delete');
        return false;
      }

      print('DEBUG FOLDER: ✓ Folder deletion verified');

      // Send notification for successful deletion
      final notificationService = NotificationService();
      await notificationService.notifySuccess(
        'Folder Deleted',
        '"${folder['name']}" has been permanently deleted',
      );

      return true;
    } catch (e) {
      print('Error deleting folder: $e');
      return false;
    }
  }

  /// Delete folder with all its contents (cascade delete)
  static Future<Map<String, dynamic>> deleteFolderWithContents(
      String folderId) async {
    final result = {
      'success': false,
      'documentsDeleted': 0,
      'foldersDeleted': 0,
      'message': ''
    };

    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) {
        print('ERROR FOLDER: No authenticated user');
        result['message'] = 'User not authenticated';
        return result;
      }

      print('DEBUG FOLDER: Cascade deleting folder: $folderId');

      // Get all documents in this folder
      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('folder_id', folderId)
          .eq('user_id', userId);

      print('DEBUG FOLDER: Found ${documents.length} documents to delete');

      // Delete each document
      int docsDeleted = 0;
      for (var doc in documents) {
        try {
          final success =
              await _deleteDocumentCompletely(doc['id'].toString(), userId);
          if (success) docsDeleted++;
        } catch (e) {
          print('WARNING FOLDER: Error deleting document ${doc['id']}: $e');
        }
      }

      result['documentsDeleted'] = docsDeleted;

      // Get all subfolders
      final subfolders = await getUserFolders(parentFolderId: folderId);

      print('DEBUG FOLDER: Found ${subfolders.length} subfolders to delete');

      // Recursively delete subfolders
      int foldersDeleted = 0;
      for (var subfolder in subfolders) {
        try {
          final subResult = await deleteFolderWithContents(subfolder['id']);
          if (subResult['success']) {
            foldersDeleted++;
            foldersDeleted += (subResult['foldersDeleted'] as int);
          }
        } catch (e) {
          print('WARNING FOLDER: Error deleting subfolder: $e');
        }
      }

      result['foldersDeleted'] = foldersDeleted;

      // Now delete the folder itself (RLS policy enforces user ownership)
      await _supabase
          .from('document_folders')
          .delete()
          .eq('id', folderId)
          .eq('user_id', userId);

      print('DEBUG FOLDER: ✓ Folder deleted successfully');

      // Verify deletion
      await Future.delayed(const Duration(milliseconds: 300));
      final verify = await _supabase
          .from('document_folders')
          .select()
          .eq('id', folderId)
          .maybeSingle();

      if (verify != null) {
        result['message'] =
            'Folder structure deleted but some operations may have failed';
        result['success'] = false;
        return result;
      }

      result['success'] = true;
      result['message'] =
          'Folder and ${result['documentsDeleted']} document(s) permanently deleted';
      print('DEBUG FOLDER: ✓ Cascade delete completed successfully');

      // Send notification for cascade delete
      final notificationService = NotificationService();
      await notificationService.notifySuccess(
        'Folder Deleted',
        '${result['documentsDeleted']} file(s) permanently removed',
      );

      return result;
    } catch (e) {
      print('ERROR FOLDER: Error in cascade delete: $e');
      result['message'] = 'Error during deletion: ${e.toString()}';
      return result;
    }
  }

  /// Helper method to completely delete a document (used by cascade delete)
  static Future<bool> _deleteDocumentCompletely(
      String documentId, String userId) async {
    try {
      // Get document info
      final doc = await _supabase
          .from('business_documents')
          .select()
          .eq('id', documentId)
          .eq('user_id', userId)
          .maybeSingle();

      if (doc == null) {
        print('Document not found for deletion: $documentId');
        return false;
      }

      final storagePath = doc['storage_path'] ?? '';

      // Delete from storage
      if (storagePath.isNotEmpty) {
        try {
          await _supabase.storage.from('documents').remove([storagePath]);
        } catch (e) {
          print('Warning: Could not delete from storage: $e');
        }
      }

      // Delete from database (RLS policy enforces user ownership)
      await _supabase
          .from('business_documents')
          .delete()
          .eq('id', documentId)
          .eq('user_id', userId);

      // Delete conversion record if exists with RLS
      try {
        await _supabase
            .from('pdf_conversions')
            .delete()
            .eq('pdf_document_id', documentId)
            .eq('user_id', userId);
      } catch (e) {
        print('DEBUG: No conversion record to delete');
      }

      return true;
    } catch (e) {
      print('Error in _deleteDocumentCompletely: $e');
      return false;
    }
  }

  /// Get document count in folder (including subfolders)
  static Future<int> getDocumentCount(String? folderId,
      {bool recursive = false}) async {
    try {
      var query = _supabase.from('business_documents').select('id');

      if (folderId != null) {
        query = query.eq('folder_id', folderId);
      } else {
        query = query.filter('folder_id', 'is', null);
      }

      final documents = await query;
      int count = documents.length;

      // If recursive, add counts from subfolders
      if (recursive) {
        final subfolders = await getUserFolders(parentFolderId: folderId);
        for (var subfolder in subfolders) {
          count += await getDocumentCount(subfolder['id'], recursive: true);
        }
      }

      return count;
    } catch (e) {
      print('Error getting document count: $e');
      return 0;
    }
  }
}
