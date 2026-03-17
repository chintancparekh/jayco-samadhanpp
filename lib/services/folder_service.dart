import 'package:supabase_flutter/supabase_flutter.dart';
import 'auth_service.dart';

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
      return result;
    } catch (e) {
      print('Error creating folder: $e');
      return null;
    }
  }

  /// Get all folders for current user
  static Future<List<Map<String, dynamic>>> getUserFolders({
    String? parentFolderId,
  }) async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

      var query =
          _supabase.from('document_folders').select().eq('user_id', userId);

      if (parentFolderId != null) {
        query = query.eq('parent_folder_id', parentFolderId);
      } else {
        query = query.filter('parent_folder_id', 'is', null);
      }

      final folders = await query.order('name', ascending: true);
      return List<Map<String, dynamic>>.from(folders);
    } catch (e) {
      print('Error fetching folders: $e');
      return [];
    }
  }

  /// Get all folders for current user (flat list, all levels)
  /// Used for move document dialog to show ALL available folders
  static Future<List<Map<String, dynamic>>> getAllUserFolders() async {
    try {
      final userId = AuthService.getCurrentUserId();
      if (userId == null) return [];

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
      print('Error fetching all folders: $e');
      return [];
    }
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
      // Check if folder has subfolders
      final subfolders = await getUserFolders(parentFolderId: folderId);
      if (subfolders.isNotEmpty) {
        print('Error: Cannot delete folder with subfolders');
        return false;
      }

      // Check if folder has documents
      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('folder_id', folderId);

      if (documents.isNotEmpty) {
        print('Error: Cannot delete folder with documents');
        return false;
      }

      // Delete folder
      await _supabase.from('document_folders').delete().eq('id', folderId);

      print('Folder deleted successfully');
      return true;
    } catch (e) {
      print('Error deleting folder: $e');
      return false;
    }
  }

  /// Force delete folder and move its contents to parent or root
  static Future<bool> deleteFolderForced(
    String folderId,
    String? targetFolderId,
  ) async {
    try {
      // Move all documents in this folder to target folder
      final documents = await _supabase
          .from('business_documents')
          .select()
          .eq('folder_id', folderId);

      for (var doc in documents) {
        await _supabase
            .from('business_documents')
            .update({'folder_id': targetFolderId}).eq('id', doc['id']);
      }

      // Move all subfolders to target
      final subfolders = await getUserFolders(parentFolderId: folderId);
      for (var subfolder in subfolders) {
        await moveFolder(subfolder['id'], targetFolderId);
      }

      // Delete the folder
      await _supabase.from('document_folders').delete().eq('id', folderId);

      print('Folder and contents moved successfully');
      return true;
    } catch (e) {
      print('Error force deleting folder: $e');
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
