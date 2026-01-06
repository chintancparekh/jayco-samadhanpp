import 'package:supabase_flutter/supabase_flutter.dart';

class AuthService {
  static final SupabaseClient _supabase = Supabase.instance.client;

  // Get current user
  static User? get currentUser => _supabase.auth.currentUser;

  // Test database connection
  static Future<bool> testDatabaseConnection() async {
    try {
      final result =
          await _supabase.from('business_profiles').select('id').limit(1);
      print('Database connection test successful: $result');
      return true;
    } catch (error) {
      print('Database connection test failed: $error');
      return false;
    }
  }

  // Sign up with email and password
  static Future<AuthResponse> signUp({
    required String email,
    required String password,
    String? fullName,
    String? companyName,
    String? contactNumber,
    String? gstNumber,
  }) async {
    try {
      // First create the auth user with metadata backup
      final userData = <String, dynamic>{};
      if (fullName != null) userData['full_name'] = fullName;
      if (companyName != null) userData['company_name'] = companyName;
      if (contactNumber != null) userData['contact_number'] = contactNumber;
      if (gstNumber != null) userData['gst_number'] = gstNumber;
      userData['created_at'] = DateTime.now().toIso8601String();

      final response = await _supabase.auth.signUp(
        email: email,
        password: password,
        data: userData,
      );

      print('Auth signup response: ${response.user?.id}');

      // If user creation was successful, create business profile in database
      if (response.user != null) {
        try {
          print(
              'Attempting to create business profile for user: ${response.user!.id}');
          await _createBusinessProfile(
            userId: response.user!.id,
            fullName: fullName ?? '',
            companyName: companyName ?? '',
            contactNumber: contactNumber,
            gstNumber: gstNumber,
          );
          print('Business profile created successfully');
        } catch (error) {
          print(
              'Warning: Could not save to database, using metadata backup: $error');
          // Don't throw error - metadata backup is sufficient for now
        }
      }

      return response;
    } catch (error) {
      print('Signup error: $error');
      rethrow;
    }
  }

  // Create business profile in database
  static Future<void> _createBusinessProfile({
    required String userId,
    required String fullName,
    required String companyName,
    String? contactNumber,
    String? gstNumber,
  }) async {
    try {
      final profileData = {
        'user_id': userId,
        'company_name':
            companyName.isNotEmpty ? companyName : 'Default Company',
        'contact_person': fullName.isNotEmpty ? fullName : 'Default Contact',
        'contact_number': contactNumber,
        'gst_number': gstNumber,
      };

      print('Inserting business profile data: $profileData');

      final result = await _supabase
          .from('business_profiles')
          .insert(profileData)
          .select();

      print('Business profile insert result: $result');
    } catch (error) {
      print('Detailed error in _createBusinessProfile: $error');
      if (error
          .toString()
          .contains('relation "public.business_profiles" does not exist')) {
        throw Exception(
            'Database table not found. Please run the SQL setup commands in Supabase.');
      } else if (error.toString().contains('permission denied')) {
        throw Exception(
            'Database permission error. Please check RLS policies in Supabase.');
      } else {
        throw Exception('Database error: $error');
      }
    }
  } // Sign in with email and password

  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _supabase.auth.signInWithPassword(
      email: email,
      password: password,
    );
    return response;
  }

  // Sign out
  static Future<void> signOut() async {
    await _supabase.auth.signOut();
  }

  // Reset password
  static Future<void> resetPassword(String email) async {
    await _supabase.auth.resetPasswordForEmail(email);
  }

  // Listen to auth state changes
  static Stream<AuthState> get authStateChanges {
    return _supabase.auth.onAuthStateChange;
  }

  // Get business data for current user
  static Future<Map<String, dynamic>?> getBusinessData() async {
    final user = currentUser;
    if (user == null) return null;

    try {
      final response = await _supabase
          .from('business_profiles')
          .select()
          .eq('user_id', user.id)
          .single();

      return {
        'id': response['id'],
        'user_id': response['user_id'],
        'company_name': response['company_name'],
        'contact_person': response['contact_person'],
        'contact_number': response['contact_number'],
        'gst_number': response['gst_number'],
        'business_address': response['business_address'],
        'business_type': response['business_type'],
        'website_url': response['website_url'],
        'description': response['description'],
        'email': user.email,
        'created_at': response['created_at'],
        'updated_at': response['updated_at'],
      };
    } catch (error) {
      print('Error fetching business data: $error');
      return null;
    }
  }

  // Legacy getter for backward compatibility
  static Map<String, dynamic>? get businessData {
    final user = currentUser;
    if (user == null) return null;

    // Return user metadata as fallback
    return {
      'full_name': user.userMetadata?['full_name'],
      'company_name': user.userMetadata?['company_name'],
      'contact_number': user.userMetadata?['contact_number'],
      'gst_number': user.userMetadata?['gst_number'],
      'email': user.email,
      'created_at': user.userMetadata?['created_at'],
      'account_type': user.userMetadata?['account_type'],
    };
  }

  // Update user business profile in database
  static Future<bool> updateBusinessProfile({
    String? companyName,
    String? contactPerson,
    String? contactNumber,
    String? gstNumber,
    String? businessAddress,
    String? businessType,
    String? websiteUrl,
    String? description,
  }) async {
    final user = currentUser;
    if (user == null) return false;

    try {
      final updates = <String, dynamic>{};

      if (companyName != null) updates['company_name'] = companyName;
      if (contactPerson != null) updates['contact_person'] = contactPerson;
      if (contactNumber != null) updates['contact_number'] = contactNumber;
      if (gstNumber != null) updates['gst_number'] = gstNumber;
      if (businessAddress != null)
        updates['business_address'] = businessAddress;
      if (businessType != null) updates['business_type'] = businessType;
      if (websiteUrl != null) updates['website_url'] = websiteUrl;
      if (description != null) updates['description'] = description;

      if (updates.isEmpty) return false;

      updates['updated_at'] = DateTime.now().toIso8601String();

      await _supabase
          .from('business_profiles')
          .update(updates)
          .eq('user_id', user.id);

      return true;
    } catch (error) {
      print('Error updating business profile: $error');
      return false;
    }
  }

  // Check if business profile exists
  static Future<bool> hasBusinessProfile() async {
    final user = currentUser;
    if (user == null) return false;

    try {
      final response = await _supabase
          .from('business_profiles')
          .select('id')
          .eq('user_id', user.id)
          .maybeSingle();

      return response != null;
    } catch (error) {
      return false;
    }
  }
}
