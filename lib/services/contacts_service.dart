import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:permission_handler/permission_handler.dart';
import 'permission_service.dart';

class ContactsService {
  /// Send SMS to contact (using URL launcher)
  static Future<bool> sendSMS({
    required String phoneNumber,
    required String message,
  }) async {
    try {
      if (!await PermissionService.isPermissionGranted(Permission.sms)) {
        return false;
      }

      final Uri smsUri = Uri(
        scheme: 'sms',
        path: phoneNumber,
        queryParameters: {'body': message},
      );

      if (await canLaunchUrl(smsUri)) {
        await launchUrl(smsUri);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error sending SMS: $e');
      return false;
    }
  }

  /// Send emergency alert to multiple contacts
  static Future<int> sendEmergencyAlert({
    required List<String> phoneNumbers,
    required String emergencyMessage,
    String? location,
  }) async {
    if (!await PermissionService.isPermissionGranted(Permission.sms)) {
      return 0;
    }

    int successCount = 0;
    final fullMessage = location != null
        ? '$emergencyMessage\n\nLocation: $location'
        : emergencyMessage;

    for (final phoneNumber in phoneNumbers) {
      try {
        final success = await sendSMS(
          phoneNumber: phoneNumber,
          message: fullMessage,
        );
        if (success) successCount++;
      } catch (e) {
        debugPrint('Failed to send SMS to $phoneNumber: $e');
      }
    }

    return successCount;
  }

  /// Make phone call
  static Future<bool> makePhoneCall(String phoneNumber) async {
    try {
      final Uri phoneUri = Uri(scheme: 'tel', path: phoneNumber);
      if (await canLaunchUrl(phoneUri)) {
        await launchUrl(phoneUri);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error making phone call: $e');
      return false;
    }
  }

  /// Send email
  static Future<bool> sendEmail({
    required String email,
    String? subject,
    String? body,
  }) async {
    try {
      final Uri emailUri = Uri(
        scheme: 'mailto',
        path: email,
        query: {
          if (subject != null) 'subject': subject,
          if (body != null) 'body': body,
        }
            .entries
            .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
            .join('&'),
      );

      if (await canLaunchUrl(emailUri)) {
        await launchUrl(emailUri);
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error sending email: $e');
      return false;
    }
  }

  /// Get emergency contacts from preferences
  static Future<List<EmergencyContact>> getEmergencyContacts() async {
    try {
      // TODO: Implement storage using SharedPreferences or your preferred method
      // This is a placeholder implementation
      return [
        const EmergencyContact(
          id: '1',
          name: 'Emergency Services',
          phone: '911',
          relationship: 'Emergency',
          isPrimary: true,
        ),
      ];
    } catch (e) {
      debugPrint('Error getting emergency contacts: $e');
      return [];
    }
  }

  /// Save emergency contacts
  static Future<bool> saveEmergencyContacts(
      List<EmergencyContact> contacts) async {
    try {
      // TODO: Implement storage using SharedPreferences or your preferred method
      debugPrint('Saving ${contacts.length} emergency contacts');
      return true;
    } catch (e) {
      debugPrint('Error saving emergency contacts: $e');
      return false;
    }
  }

  /// Add emergency contact
  static Future<bool> addEmergencyContact(EmergencyContact contact) async {
    try {
      final contacts = await getEmergencyContacts();
      contacts.add(contact);
      return await saveEmergencyContacts(contacts);
    } catch (e) {
      debugPrint('Error adding emergency contact: $e');
      return false;
    }
  }

  /// Remove emergency contact
  static Future<bool> removeEmergencyContact(String contactId) async {
    try {
      final contacts = await getEmergencyContacts();
      contacts.removeWhere((contact) => contact.id == contactId);
      return await saveEmergencyContacts(contacts);
    } catch (e) {
      debugPrint('Error removing emergency contact: $e');
      return false;
    }
  }

  /// Validate phone number format
  static bool isValidPhoneNumber(String phoneNumber) {
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');

    // Basic validation - adjust according to your requirements
    return cleanNumber.length >= 10 && cleanNumber.length <= 15;
  }

  /// Format phone number for display
  static String formatPhoneNumber(String phoneNumber) {
    final cleanNumber = phoneNumber.replaceAll(RegExp(r'[^\d]'), '');

    if (cleanNumber.length == 10) {
      return '(${cleanNumber.substring(0, 3)}) ${cleanNumber.substring(3, 6)}-${cleanNumber.substring(6)}';
    } else if (cleanNumber.length == 11 && cleanNumber.startsWith('1')) {
      return '+1 (${cleanNumber.substring(1, 4)}) ${cleanNumber.substring(4, 7)}-${cleanNumber.substring(7)}';
    }

    return phoneNumber; // Return original if can't format
  }

  /// Get SMS permission status
  static Future<bool> canSendSMS() async {
    return await PermissionService.isPermissionGranted(Permission.sms);
  }

  /// Get contacts permission status
  static Future<bool> canAccessContacts() async {
    return await PermissionService.isPermissionGranted(Permission.contacts);
  }
}

/// Emergency contact model
class EmergencyContact {
  final String id;
  final String name;
  final String phone;
  final String? email;
  final String relationship;
  final bool isPrimary;
  final DateTime? createdAt;

  const EmergencyContact({
    required this.id,
    required this.name,
    required this.phone,
    this.email,
    required this.relationship,
    this.isPrimary = false,
    this.createdAt,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'phone': phone,
      'email': email,
      'relationship': relationship,
      'isPrimary': isPrimary,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  factory EmergencyContact.fromJson(Map<String, dynamic> json) {
    return EmergencyContact(
      id: json['id'],
      name: json['name'],
      phone: json['phone'],
      email: json['email'],
      relationship: json['relationship'],
      isPrimary: json['isPrimary'] ?? false,
      createdAt:
          json['createdAt'] != null ? DateTime.parse(json['createdAt']) : null,
    );
  }

  EmergencyContact copyWith({
    String? id,
    String? name,
    String? phone,
    String? email,
    String? relationship,
    bool? isPrimary,
    DateTime? createdAt,
  }) {
    return EmergencyContact(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      relationship: relationship ?? this.relationship,
      isPrimary: isPrimary ?? this.isPrimary,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// Relationship types for emergency contacts
class ContactRelationship {
  static const String family = 'Family';
  static const String friend = 'Friend';
  static const String colleague = 'Colleague';
  static const String supervisor = 'Supervisor';
  static const String emergency = 'Emergency';
  static const String medical = 'Medical';
  static const String other = 'Other';

  static const List<String> all = [
    family,
    friend,
    colleague,
    supervisor,
    emergency,
    medical,
    other,
  ];
}
