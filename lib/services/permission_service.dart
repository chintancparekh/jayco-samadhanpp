import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class PermissionService {
  /// Request storage permission on-demand when needed
  /// Android 13+: Uses granular permissions (photos, videos)
  /// Older Android: Uses storage permission
  static Future<bool> requestStoragePermission(BuildContext context) async {
    try {
      // For Android 13+: Try granular permissions first
      PermissionStatus result;

      final photosStatus = await Permission.photos.status;
      final videosStatus = await Permission.videos.status;

      // If either is already granted, return true
      if (photosStatus == PermissionStatus.granted ||
          videosStatus == PermissionStatus.granted) {
        print('DEBUG PERM: Storage (photos/videos) already granted');
        return true;
      }

      // Request photos first (most common for uploads)
      result = await Permission.photos.request();

      if (result == PermissionStatus.granted) {
        print('DEBUG PERM: Photos permission granted');
        return true;
      }

      // If photos denied, try videos as fallback
      result = await Permission.videos.request();

      if (result == PermissionStatus.granted) {
        print('DEBUG PERM: Videos permission granted');
        return true;
      }

      // For older Android versions, also try storage permission
      result = await Permission.storage.request();
      print('DEBUG PERM: Storage permission result - $result');

      return result == PermissionStatus.granted;
    } catch (e) {
      print('Error requesting storage permission: $e');
      return false;
    }
  }

  /// Request camera permission on-demand when needed
  /// Called when user opens the camera to take a photo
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

  /// Check if a specific permission is granted (without requesting)
  /// Used for checking permissions that are optional or non-critical
  static Future<bool> isPermissionGranted(Permission permission) async {
    try {
      final status = await permission.status;
      return status == PermissionStatus.granted;
    } catch (e) {
      print('Error checking permission: $e');
      return false;
    }
  }

  /// Open app settings
  static Future<bool> openSettings() async {
    return await openAppSettings();
  }

  /// Check storage permission status for UI indicators
  /// Android 13+: Checks granular permissions (photos, videos)
  /// Returns: 'granted', 'denied', or 'permanent'
  static Future<String> getStoragePermissionStatus() async {
    try {
      // Check Android 13+ granular permissions first
      final photosStatus = await Permission.photos.status;
      final videosStatus = await Permission.videos.status;
      final storageStatus = await Permission.storage.status;

      // If any is granted, return granted
      if (photosStatus == PermissionStatus.granted ||
          videosStatus == PermissionStatus.granted ||
          storageStatus == PermissionStatus.granted) {
        print('DEBUG PERM: Storage permission is granted');
        return 'granted';
      }

      // If all are permanently denied, return permanent
      if (photosStatus == PermissionStatus.permanentlyDenied &&
          videosStatus == PermissionStatus.permanentlyDenied &&
          storageStatus == PermissionStatus.permanentlyDenied) {
        print('DEBUG PERM: Storage permission is permanently denied');
        return 'permanent';
      }

      print('DEBUG PERM: Storage permission is denied');
      return 'denied';
    } catch (e) {
      print('Error checking storage status: $e');
      return 'denied';
    }
  }

  /// Check camera permission status for UI indicators
  /// Returns: 'granted', 'denied', or 'permanent'
  static Future<String> getCameraPermissionStatus() async {
    try {
      final status = await Permission.camera.status;
      if (status == PermissionStatus.granted) {
        return 'granted';
      } else if (status == PermissionStatus.permanentlyDenied) {
        return 'permanent';
      }
      return 'denied';
    } catch (e) {
      print('Error checking camera status: $e');
      return 'denied';
    }
  }
}
