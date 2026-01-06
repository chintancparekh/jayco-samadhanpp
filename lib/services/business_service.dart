import 'package:supabase_flutter/supabase_flutter.dart';

class BusinessService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  // Business Profile Model
  static Future<BusinessProfile?> getBusinessProfile(String userId) async {
    try {
      final response = await _supabase
          .from('business_profiles')
          .select()
          .eq('user_id', userId)
          .single();

      return BusinessProfile.fromJson(response);
    } catch (error) {
      print('Error fetching business profile: $error');
      return null;
    }
  }

  // Create business profile
  static Future<bool> createBusinessProfile(BusinessProfile profile) async {
    try {
      await _supabase.from('business_profiles').insert(profile.toJson());
      return true;
    } catch (error) {
      print('Error creating business profile: $error');
      return false;
    }
  }

  // Update business profile
  static Future<bool> updateBusinessProfile(
      String userId, Map<String, dynamic> updates) async {
    try {
      updates['updated_at'] = DateTime.now().toIso8601String();

      await _supabase
          .from('business_profiles')
          .update(updates)
          .eq('user_id', userId);

      return true;
    } catch (error) {
      print('Error updating business profile: $error');
      return false;
    }
  }

  // Delete business profile
  static Future<bool> deleteBusinessProfile(String userId) async {
    try {
      await _supabase.from('business_profiles').delete().eq('user_id', userId);

      return true;
    } catch (error) {
      print('Error deleting business profile: $error');
      return false;
    }
  }

  // Search business profiles (for admin use)
  static Future<List<BusinessProfile>> searchBusinessProfiles({
    String? companyName,
    String? businessType,
    int limit = 50,
  }) async {
    try {
      var query = _supabase.from('business_profiles').select();

      if (companyName != null && companyName.isNotEmpty) {
        query = query.ilike('company_name', '%$companyName%');
      }

      if (businessType != null && businessType.isNotEmpty) {
        query = query.eq('business_type', businessType);
      }

      final response = await query.limit(limit);

      return response.map((json) => BusinessProfile.fromJson(json)).toList();
    } catch (error) {
      print('Error searching business profiles: $error');
      return [];
    }
  }
}

// Business Profile Model
class BusinessProfile {
  final String? id;
  final String userId;
  final String companyName;
  final String contactPerson;
  final String? contactNumber;
  final String? gstNumber;
  final String? businessAddress;
  final String? businessType;
  final String? websiteUrl;
  final String? description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  BusinessProfile({
    this.id,
    required this.userId,
    required this.companyName,
    required this.contactPerson,
    this.contactNumber,
    this.gstNumber,
    this.businessAddress,
    this.businessType,
    this.websiteUrl,
    this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory BusinessProfile.fromJson(Map<String, dynamic> json) {
    return BusinessProfile(
      id: json['id'],
      userId: json['user_id'],
      companyName: json['company_name'],
      contactPerson: json['contact_person'],
      contactNumber: json['contact_number'],
      gstNumber: json['gst_number'],
      businessAddress: json['business_address'],
      businessType: json['business_type'],
      websiteUrl: json['website_url'],
      description: json['description'],
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'])
          : null,
      updatedAt: json['updated_at'] != null
          ? DateTime.parse(json['updated_at'])
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id != null) 'id': id,
      'user_id': userId,
      'company_name': companyName,
      'contact_person': contactPerson,
      'contact_number': contactNumber,
      'gst_number': gstNumber,
      'business_address': businessAddress,
      'business_type': businessType,
      'website_url': websiteUrl,
      'description': description,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
    };
  }

  BusinessProfile copyWith({
    String? id,
    String? userId,
    String? companyName,
    String? contactPerson,
    String? contactNumber,
    String? gstNumber,
    String? businessAddress,
    String? businessType,
    String? websiteUrl,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return BusinessProfile(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      companyName: companyName ?? this.companyName,
      contactPerson: contactPerson ?? this.contactPerson,
      contactNumber: contactNumber ?? this.contactNumber,
      gstNumber: gstNumber ?? this.gstNumber,
      businessAddress: businessAddress ?? this.businessAddress,
      businessType: businessType ?? this.businessType,
      websiteUrl: websiteUrl ?? this.websiteUrl,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  String toString() {
    return 'BusinessProfile(companyName: $companyName, contactPerson: $contactPerson, userId: $userId)';
  }
}
