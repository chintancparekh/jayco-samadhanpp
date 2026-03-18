import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

class PermissionService {
  static const List<Permission> _requiredPermissions = [
    Permission.camera,
    Permission.storage,
    Permission.contacts,
    Permission.sms,
    Permission.phone,
  ];

  // Preference keys (public for external access)
  static const String storagePermKey = 'storage_permission_';
  static const String cameraPermKey = 'camera_permission_';

  /// Get stored permission preference (true = always allow, false = denied/revoked)
  static Future<bool?> getStoredPermissionPreference(
      String permissionKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(permissionKey);
    } catch (e) {
      print('Error getting permission preference: $e');
      return null;
    }
  }

  /// Save permission preference
  static Future<void> savePermissionPreference(
      String permissionKey, bool allowAlways) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(permissionKey, allowAlways);
      print('DEBUG PERM: Saved preference $permissionKey = $allowAlways');
    } catch (e) {
      print('Error saving permission preference: $e');
    }
  }

  /// Clear permission preference (resets to ask again)
  static Future<void> clearPermissionPreference(String permissionKey) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(permissionKey);
      print('DEBUG PERM: Cleared preference $permissionKey');
    } catch (e) {
      print('Error clearing permission preference: $e');
    }
  }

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

  /// Show enhanced permission dialog with "Only for Now" and "Always Allow" options
  static Future<bool?> showEnhancedPermissionDialog(
    BuildContext context,
    String title,
    String message,
    String description,
  ) async {
    return await showDialog<bool?>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.security, color: AppTheme.primaryOrange),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: Colors.blue[600], size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          description,
                          style: GoogleFonts.inter(
                            fontSize: 12,
                            color: Colors.blue[800],
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(null),
              child: Text(
                'Deny',
                style: GoogleFonts.inter(color: Colors.red[600]),
              ),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(
                'Only for Now',
                style: GoogleFonts.inter(color: AppTheme.primaryOrange),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryOrange,
                foregroundColor: Colors.white,
              ),
              child: Text(
                'Always Allow',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        );
      },
    );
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

  /// Handle storage permission with persistent preference
  static Future<bool> requestStoragePermission(BuildContext context) async {
    print('DEBUG PERM: Checking storage permission...');
    final storageStatus = await Permission.storage.status;

    print('DEBUG PERM: Storage status: $storageStatus');

    // Check if already granted by system
    if (storageStatus == PermissionStatus.granted) {
      print('DEBUG PERM: ✓ Storage permission already granted by system');
      return true;
    }

    // Check stored preference
    final storedPref = await getStoredPermissionPreference(storagePermKey);

    if (storedPref == true) {
      // User previously chose "Always Allow"
      print('DEBUG PERM: User previously chose "Always Allow"');
      return true;
    }

    if (storageStatus == PermissionStatus.denied || storedPref == null) {
      print('DEBUG PERM: Showing enhanced permission dialog...');

      final result = await showEnhancedPermissionDialog(
        context,
        'Storage Permission',
        'This app needs storage access to upload and manage documents.',
        'We never access your personal files. We only manage documents that you upload to the app. This helps us store and retrieve your business documents securely.',
      );

      if (result == null) {
        // User clicked Deny
        print('DEBUG PERM: User denied storage permission');
        await savePermissionPreference(storagePermKey, false);
        return false;
      } else if (result == false) {
        // User clicked "Only for Now"
        // Allow upload this time WITHOUT requesting system permission
        // Don't save preference, so it asks again on next app launch
        print(
            'DEBUG PERM: User chose "Only for Now" - allowing current upload');
        return true;
      } else {
        // User clicked "Always Allow"
        print('DEBUG PERM: User chose "Always Allow"');
        await savePermissionPreference(storagePermKey, true);
        final status = await Permission.storage.request();
        return status == PermissionStatus.granted;
      }
    }

    if (storageStatus == PermissionStatus.permanentlyDenied) {
      print('DEBUG PERM: Storage permission permanently denied');
      await showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.lock_outline, color: Colors.red[600]),
              const SizedBox(width: 12),
              Text(
                'Permission Permanently Denied',
                style: GoogleFonts.inter(fontWeight: FontWeight.w600),
              ),
            ],
          ),
          content: Text(
            'Storage permission was permanently denied. Please enable it in app settings to upload documents.',
            style: GoogleFonts.inter(height: 1.5),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                openAppSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryOrange,
                foregroundColor: Colors.white,
              ),
              child: const Text('Open Settings'),
            ),
          ],
        ),
      );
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
