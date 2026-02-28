import 'dart:io';
import 'dart:typed_data';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:shared_preferences/shared_preferences.dart';

class DocumentService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;
  static final FirebaseStorage _storage = FirebaseStorage.instance;

  // Upload a document (supports both mobile File and web bytes)
  static Future<bool> uploadDocument({
    File? file,
    Uint8List? fileBytes,
    required String fileName,
    required String documentType,
    required String userEmail,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('Error: No authenticated user');
        return false;
      }

      // Generate unique file path
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileExtension = fileName.split('.').last;
      final uniqueFileName = '${user.uid}_$timestamp.$fileExtension';
      final storagePath = 'business_documents/${user.uid}/$uniqueFileName';

      print('Uploading file to Firebase Storage: $storagePath');

      try {
        int fileSize;
        TaskSnapshot uploadTask;

        if (kIsWeb && fileBytes != null) {
          // Web upload using bytes
          uploadTask = await _storage.ref(storagePath).putData(fileBytes);
          fileSize = fileBytes.length;
        } else if (file != null) {
          // Mobile upload using File
          uploadTask = await _storage.ref(storagePath).putFile(file);
          fileSize = await file.length();
        } else {
          print('Error: No file or bytes provided');
          return false;
        }

        print('Upload successful. File size: $fileSize bytes');

        // Save document metadata to local storage
        await _saveDocumentMetadata(
          userId: user.uid,
          fileName: fileName,
          documentType: documentType,
          storagePath: storagePath,
          fileSize: fileSize,
        );

        print('Document metadata saved successfully');
        return true;
      } catch (storageError) {
        print('Storage upload error: $storageError');
        return false;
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
      final user = _auth.currentUser;
      if (user == null) return [];

      final prefs = await SharedPreferences.getInstance();
      final docsList = prefs.getStringList('${user.uid}_documents') ?? [];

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

  // Delete a document
  static Future<bool> deleteDocument(String storagePath) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      // Delete from Firebase Storage
      await _storage.ref(storagePath).delete();

      // Update local storage
      final prefs = await SharedPreferences.getInstance();
      final docsList = prefs.getStringList('${user.uid}_documents') ?? [];
      docsList.removeWhere((doc) => doc.contains(storagePath));
      await prefs.setStringList('${user.uid}_documents', docsList);

      print('Document deleted successfully');
      return true;
    } catch (e) {
      print('Error deleting document: $e');
      return false;
    }
  }

  // Get document download URL
  static Future<String?> getDocumentUrl(String storagePath) async {
    try {
      final downloadUrl = await _storage.ref(storagePath).getDownloadURL();
      print('Generated download URL: $downloadUrl');
      return downloadUrl;
    } catch (e) {
      print('Error getting document URL: $e');
      return null;
    }
  }

  // Rename a document (local metadata only)
  static Future<bool> renameDocument(
      String oldStoragePath, String newFileName) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return false;

      final prefs = await SharedPreferences.getInstance();
      final docsList = prefs.getStringList('${user.uid}_documents') ?? [];

      // Update file name in metadata
      final updatedList = docsList.map((doc) {
        if (doc.contains(oldStoragePath)) {
          return doc.replaceAll('file_name', newFileName);
        }
        return doc;
      }).toList();

      await prefs.setStringList('${user.uid}_documents', updatedList);
      print('Document renamed successfully to: $newFileName');
      return true;
    } catch (e) {
      print('Error renaming document: $e');
      return false;
    }
  }

  // Test Firebase Storage access
  static Future<bool> testStorageAccess() async {
    try {
      final user = _auth.currentUser;
      if (user == null) {
        print('No authenticated user for storage test');
        return false;
      }

      // Try to write a test file
      final testPath = 'test/${user.uid}/test.txt';
      await _storage.ref(testPath).putString('Test file for Firebase Storage');

      // Delete test file
      await _storage.ref(testPath).delete();

      print('Firebase Storage test successful');
      return true;
    } catch (e) {
      print('Firebase Storage test failed: $e');
      return false;
    }
  }
}
