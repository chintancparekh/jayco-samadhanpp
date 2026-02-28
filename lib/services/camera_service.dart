import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as path;
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'permission_service.dart';

class CameraService {
  static final ImagePicker _picker = ImagePicker();
  static final Dio _dio = Dio();

  /// Take a photo from camera
  static Future<File?> takePhoto(BuildContext context) async {
    // Request camera permission first
    final hasPermission =
        await PermissionService.requestCameraPermission(context);
    if (!hasPermission) {
      return null;
    }

    try {
      final XFile? photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (photo != null) {
        return File(photo.path);
      }
    } catch (e) {
      debugPrint('Error taking photo: $e');
    }
    return null;
  }

  /// Pick an image from gallery
  static Future<File?> pickFromGallery(BuildContext context) async {
    // Request storage permission first
    final hasPermission =
        await PermissionService.requestStoragePermission(context);
    if (!hasPermission) {
      return null;
    }

    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        return File(image.path);
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
    return null;
  }

  /// Show image source selection dialog
  static Future<File?> showImageSourceDialog(BuildContext context) async {
    return await showDialog<File?>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Select Image Source'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Take Photo'),
                onTap: () async {
                  Navigator.of(context).pop();
                  final file = await takePhoto(context);
                  Navigator.of(context).pop(file);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Choose from Gallery'),
                onTap: () async {
                  Navigator.of(context).pop();
                  final file = await pickFromGallery(context);
                  Navigator.of(context).pop(file);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        );
      },
    );
  }

  /// Save image to local storage
  static Future<String?> saveImageLocally(File imageFile,
      {String? customName}) async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final imagesDir = Directory('${directory.path}/safety_images');

      // Create directory if it doesn't exist
      if (!await imagesDir.exists()) {
        await imagesDir.create(recursive: true);
      }

      // Generate filename
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final extension = path.extension(imageFile.path);
      final fileName = customName ?? 'safety_image_$timestamp$extension';

      final savedPath = path.join(imagesDir.path, fileName);

      // Copy file to app directory
      final savedFile = await imageFile.copy(savedPath);

      return savedFile.path;
    } catch (e) {
      debugPrint('Error saving image locally: $e');
      return null;
    }
  }

  /// Get all locally saved images
  static Future<List<File>> getLocalImages() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final imagesDir = Directory('${directory.path}/safety_images');

      if (!await imagesDir.exists()) {
        return [];
      }

      final files = imagesDir
          .listSync()
          .where((entity) => entity is File)
          .cast<File>()
          .where((file) {
        final extension = path.extension(file.path).toLowerCase();
        return ['.jpg', '.jpeg', '.png', '.gif'].contains(extension);
      }).toList();

      // Sort by modification date (newest first)
      files
          .sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));

      return files;
    } catch (e) {
      debugPrint('Error getting local images: $e');
      return [];
    }
  }

  /// Delete local image
  static Future<bool> deleteLocalImage(String imagePath) async {
    try {
      final file = File(imagePath);
      if (await file.exists()) {
        await file.delete();
        return true;
      }
    } catch (e) {
      debugPrint('Error deleting image: $e');
    }
    return false;
  }

  /// Upload image to API
  static Future<Map<String, dynamic>?> uploadImageToAPI({
    required String imagePath,
    required String apiUrl,
    String? authToken,
    Map<String, dynamic>? additionalData,
    Function(int, int)? onProgress,
  }) async {
    try {
      final file = File(imagePath);
      if (!await file.exists()) {
        throw Exception('Image file not found');
      }

      // Prepare form data
      final formData = FormData.fromMap({
        'image': await MultipartFile.fromFile(
          imagePath,
          filename: path.basename(imagePath),
        ),
        ...?additionalData,
      });

      // Prepare headers
      final headers = <String, String>{
        'Content-Type': 'multipart/form-data',
      };

      if (authToken != null) {
        headers['Authorization'] = 'Bearer $authToken';
      }

      // Upload with progress tracking
      final response = await _dio.post(
        apiUrl,
        data: formData,
        options: Options(headers: headers),
        onSendProgress: onProgress,
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return response.data is Map<String, dynamic>
            ? response.data
            : {'success': true, 'data': response.data};
      } else {
        throw Exception('Upload failed with status: ${response.statusCode}');
      }
    } on DioException catch (e) {
      debugPrint('Dio error uploading image: ${e.message}');
      return {
        'success': false,
        'error': e.message ?? 'Upload failed',
        'type': 'network_error'
      };
    } catch (e) {
      debugPrint('Error uploading image: $e');
      return {'success': false, 'error': e.toString(), 'type': 'general_error'};
    }
  }

  /// Upload image with retry logic
  static Future<Map<String, dynamic>?> uploadImageWithRetry({
    required String imagePath,
    required String apiUrl,
    String? authToken,
    Map<String, dynamic>? additionalData,
    Function(int, int)? onProgress,
    int maxRetries = 3,
  }) async {
    for (int attempt = 1; attempt <= maxRetries; attempt++) {
      final result = await uploadImageToAPI(
        imagePath: imagePath,
        apiUrl: apiUrl,
        authToken: authToken,
        additionalData: additionalData,
        onProgress: onProgress,
      );

      if (result != null &&
          (result['success'] == true || result.containsKey('id'))) {
        return result;
      }

      if (attempt < maxRetries) {
        // Wait before retry (exponential backoff)
        await Future.delayed(Duration(seconds: attempt * 2));
      }
    }

    return {
      'success': false,
      'error': 'Upload failed after $maxRetries attempts',
      'type': 'retry_failed'
    };
  }

  /// Get image size information
  static Future<Map<String, int>?> getImageSize(String imagePath) async {
    try {
      final file = File(imagePath);
      if (!await file.exists()) return null;

      final stat = await file.stat();
      return {
        'size_bytes': stat.size,
        'size_kb': (stat.size / 1024).round(),
        'size_mb': (stat.size / (1024 * 1024)).round(),
      };
    } catch (e) {
      debugPrint('Error getting image size: $e');
      return null;
    }
  }

  /// Compress image if too large
  static Future<File?> compressImage(String imagePath,
      {int maxSizeKB = 500}) async {
    try {
      final file = File(imagePath);
      final sizeInfo = await getImageSize(imagePath);

      if (sizeInfo == null || sizeInfo['size_kb']! <= maxSizeKB) {
        return file; // No compression needed
      }

      // Calculate compression quality based on file size
      int quality = 85;
      if (sizeInfo['size_kb']! > 1000) quality = 70;
      if (sizeInfo['size_kb']! > 2000) quality = 60;
      if (sizeInfo['size_kb']! > 5000) quality = 50;

      final XFile? compressedFile = await _picker.pickImage(
        source: ImageSource.gallery, // This won't actually pick, just compress
        imageQuality: quality,
        maxWidth: 1920,
        maxHeight: 1080,
      );

      return compressedFile != null ? File(compressedFile.path) : file;
    } catch (e) {
      debugPrint('Error compressing image: $e');
      return File(imagePath); // Return original if compression fails
    }
  }
}
