import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class PermissionService {
  static const List<Permission> _requiredPermissions = [
    Permission.camera,
    Permission.storage,
    Permission.contacts,
    Permission.sms,
    Permission.phone,
  ];

  /// Check if all required permissions are granted
  static Future<bool> areAllPermissionsGranted() async {
    for (Permission permission in _requiredPermissions) {
      final status = await permission.status;
      if (status != PermissionStatus.granted) {
        return false;
      }
    }
    return true;
  }

  /// Request all required permissions
  static Future<bool> requestAllPermissions() async {
    Map<Permission, PermissionStatus> statuses =
        await _requiredPermissions.request();

    // Check if all permissions are granted
    return statuses.values.every(
      (status) => status == PermissionStatus.granted,
    );
  }

  /// Request specific permission
  static Future<bool> requestPermission(Permission permission) async {
    final status = await permission.request();
    return status == PermissionStatus.granted;
  }

  /// Check specific permission
  static Future<bool> isPermissionGranted(Permission permission) async {
    final status = await permission.status;
    return status == PermissionStatus.granted;
  }

  /// Show permission rationale dialog
  static Future<bool> showPermissionDialog(
    BuildContext context,
    String title,
    String message,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (BuildContext context) {
            return AlertDialog(
              title: Text(title),
              content: Text(message),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Grant Permission'),
                ),
              ],
            );
          },
        ) ??
        false;
  }

  /// Handle camera permission specifically
  static Future<bool> requestCameraPermission(BuildContext context) async {
    final cameraStatus = await Permission.camera.status;

    if (cameraStatus == PermissionStatus.granted) {
      return true;
    }

    if (cameraStatus == PermissionStatus.denied) {
      final shouldRequest = await showPermissionDialog(
        context,
        'Camera Permission',
        'This app needs camera access to take photos for safety reports. Please grant camera permission.',
      );

      if (shouldRequest) {
        final status = await Permission.camera.request();
        return status == PermissionStatus.granted;
      }
    }

    if (cameraStatus == PermissionStatus.permanentlyDenied) {
      await showPermissionDialog(
        context,
        'Camera Permission Required',
        'Camera permission was permanently denied. Please enable it in app settings.',
      );
      await openAppSettings();
    }

    return false;
  }

  /// Handle storage permission specifically
  static Future<bool> requestStoragePermission(BuildContext context) async {
    final storageStatus = await Permission.storage.status;

    if (storageStatus == PermissionStatus.granted) {
      return true;
    }

    if (storageStatus == PermissionStatus.denied) {
      final shouldRequest = await showPermissionDialog(
        context,
        'Storage Permission',
        'This app needs storage access to save and manage safety photos and documents.',
      );

      if (shouldRequest) {
        final status = await Permission.storage.request();
        return status == PermissionStatus.granted;
      }
    }

    if (storageStatus == PermissionStatus.permanentlyDenied) {
      await showPermissionDialog(
        context,
        'Storage Permission Required',
        'Storage permission was permanently denied. Please enable it in app settings.',
      );
      await openAppSettings();
    }

    return false;
  }

  /// Handle contacts permission specifically
  static Future<bool> requestContactsPermission(BuildContext context) async {
    final contactsStatus = await Permission.contacts.status;

    if (contactsStatus == PermissionStatus.granted) {
      return true;
    }

    if (contactsStatus == PermissionStatus.denied) {
      final shouldRequest = await showPermissionDialog(
        context,
        'Contacts Permission',
        'This app needs contacts access to manage emergency contacts and team members.',
      );

      if (shouldRequest) {
        final status = await Permission.contacts.request();
        return status == PermissionStatus.granted;
      }
    }

    if (contactsStatus == PermissionStatus.permanentlyDenied) {
      await showPermissionDialog(
        context,
        'Contacts Permission Required',
        'Contacts permission was permanently denied. Please enable it in app settings.',
      );
      await openAppSettings();
    }

    return false;
  }

  /// Handle SMS permission specifically
  static Future<bool> requestSmsPermission(BuildContext context) async {
    final smsStatus = await Permission.sms.status;

    if (smsStatus == PermissionStatus.granted) {
      return true;
    }

    if (smsStatus == PermissionStatus.denied) {
      final shouldRequest = await showPermissionDialog(
        context,
        'SMS Permission',
        'This app needs SMS access to send emergency alerts and safety notifications.',
      );

      if (shouldRequest) {
        final status = await Permission.sms.request();
        return status == PermissionStatus.granted;
      }
    }

    if (smsStatus == PermissionStatus.permanentlyDenied) {
      await showPermissionDialog(
        context,
        'SMS Permission Required',
        'SMS permission was permanently denied. Please enable it in app settings.',
      );
      await openAppSettings();
    }

    return false;
  }

  /// Request permissions on app startup
  static Future<void> requestPermissionsOnStartup(BuildContext context) async {
    final allGranted = await areAllPermissionsGranted();

    if (!allGranted) {
      final shouldRequest = await showPermissionDialog(
        context,
        'App Permissions',
        'Jayco Safety Management needs several permissions to function properly:\n\n'
            '• Camera: Take safety photos\n'
            '• Storage: Save documents\n'
            '• Contacts: Manage team members\n'
            '• SMS: Send emergency alerts\n\n'
            'Would you like to grant these permissions?',
      );

      if (shouldRequest) {
        await requestAllPermissions();
      }
    }
  }

  /// Get permission status description
  static String getPermissionStatusDescription(PermissionStatus status) {
    switch (status) {
      case PermissionStatus.granted:
        return 'Granted';
      case PermissionStatus.denied:
        return 'Denied';
      case PermissionStatus.restricted:
        return 'Restricted';
      case PermissionStatus.limited:
        return 'Limited';
      case PermissionStatus.permanentlyDenied:
        return 'Permanently Denied';
      case PermissionStatus.provisional:
        return 'Provisional';
    }
  }

  /// Open app settings
  static Future<bool> openSettings() async {
    return await openAppSettings();
  }
}
