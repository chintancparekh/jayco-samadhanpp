import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class PermissionService {
  static const String storagePermKey = 'storage_permission_';
  static const String cameraPermKey = 'camera_permission_';

  /// Simple storage permission request - no dialogs, just request
  static Future<bool> requestStoragePermission(BuildContext context) async {
    try {
      final status = await Permission.storage.status;
      if (status == PermissionStatus.granted) {
        return true;
      }

      final result = await Permission.storage.request();
      return result == PermissionStatus.granted;
    } catch (e) {
      print('Error requesting storage permission: $e');
      return false;
    }
  }

  /// Simple camera permission request - no dialogs, just request
  static Future<bool> requestCameraPermission(BuildContext context) async {
    try {
      final status = await Permission.camera.status;
      if (status == PermissionStatus.granted) {
        return true;
      }

      final result = await Permission.camera.request();
      return result == PermissionStatus.granted;
    } catch (e) {
      print('Error requesting camera permission: $e');
      return false;
    }
  }

  /// Check if storage permission is granted
  static Future<bool> isStorageGranted() async {
    try {
      final status = await Permission.storage.status;
      return status == PermissionStatus.granted;
    } catch (e) {
      return false;
    }
  }

  /// Check if camera permission is granted
  static Future<bool> isCameraGranted() async {
    try {
      final status = await Permission.camera.status;
      return status == PermissionStatus.granted;
    } catch (e) {
      return false;
    }
  }

  /// Open app settings
  static Future<bool> openSettings() async {
    return await openAppSettings();
  }
}
