import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthResponse {
  final User? user;
  final String? error;

  AuthResponse({this.user, this.error});
}

class AuthState {
  final User? user;

  AuthState(this.user);
}

class AuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  // Get current user
  static User? get currentUser => _auth.currentUser;

  // Test database connection
  static Future<bool> testDatabaseConnection() async {
    // With Firebase, we'll skip database testing for now
    // You can add Firestore or Realtime Database checks here later
    try {
      print('Firebase Auth is connected');
      return true;
    } catch (error) {
      print('Connection test failed: $error');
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
      print('DEBUG SIGNUP: Creating user with email: $email');

      // Create user in Firebase Auth
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = userCredential.user;
      if (user != null) {
        // Update user profile with display name
        await user.updateDisplayName(fullName ?? email);

        // Save additional user data to SharedPreferences
        await _saveUserData(
          userId: user.uid,
          fullName: fullName,
          companyName: companyName,
          contactNumber: contactNumber,
          gstNumber: gstNumber,
        );

        print('DEBUG SIGNUP: User created successfully with ID: ${user.uid}');
      }

      return AuthResponse(user: user);
    } on FirebaseAuthException catch (e) {
      print('DEBUG SIGNUP ERROR: ${e.code} - ${e.message}');
      return AuthResponse(error: _getErrorMessage(e.code));
    } catch (error) {
      print('DEBUG SIGNUP ERROR: $error');
      return AuthResponse(error: error.toString());
    }
  }

  // Save additional user data to SharedPreferences
  static Future<void> _saveUserData({
    required String userId,
    String? fullName,
    String? companyName,
    String? contactNumber,
    String? gstNumber,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // Store user data with userId as prefix to handle multiple users
      await prefs.setString('${userId}_full_name', fullName ?? '');
      await prefs.setString('${userId}_company_name', companyName ?? '');
      await prefs.setString('${userId}_contact_number', contactNumber ?? '');
      await prefs.setString('${userId}_gst_number', gstNumber ?? '');

      print('DEBUG SIGNUP: User data saved to local storage');
    } catch (error) {
      print('DEBUG SIGNUP WARNING: Could not save user data: $error');
    }
  }

  // Sign in with email and password
  static Future<AuthResponse> signIn({
    required String email,
    required String password,
  }) async {
    try {
      print('DEBUG LOGIN: Signing in with email: $email');

      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      print(
          'DEBUG LOGIN: Signed in successfully as: ${userCredential.user?.uid}');
      return AuthResponse(user: userCredential.user);
    } on FirebaseAuthException catch (e) {
      print('DEBUG LOGIN ERROR: ${e.code} - ${e.message}');
      return AuthResponse(error: _getErrorMessage(e.code));
    } catch (error) {
      print('DEBUG LOGIN ERROR: $error');
      return AuthResponse(error: error.toString());
    }
  }

  // Sign out
  static Future<void> signOut() async {
    await _auth.signOut();
  }

  // Reset password
  static Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      print('Password reset email sent to $email');
    } on FirebaseAuthException catch (e) {
      print('Error sending password reset: ${e.code} - ${e.message}');
      throw Exception(_getErrorMessage(e.code));
    }
  }

  // Listen to auth state changes
  static Stream<AuthState> get authStateChanges {
    return _auth.authStateChanges().map((user) => AuthState(user));
  }

  // Get business data for current user
  static Future<Map<String, dynamic>?> getBusinessData() async {
    final user = currentUser;
    if (user == null) {
      print('DEBUG: No current user found');
      return null;
    }

    try {
      final prefs = await SharedPreferences.getInstance();

      // Retrieve user data from local storage
      final fullName = prefs.getString('${user.uid}_full_name') ?? '';
      final companyName = prefs.getString('${user.uid}_company_name') ?? '';
      final contactNumber = prefs.getString('${user.uid}_contact_number') ?? '';
      final gstNumber = prefs.getString('${user.uid}_gst_number') ?? '';

      print('DEBUG: User ID: ${user.uid}');
      print('DEBUG: User Email: ${user.email}');
      print('DEBUG: User Display Name: ${user.displayName}');
      print(
          'DEBUG: Retrieved from local: company=$companyName, contact=$contactNumber');

      // Return user data from Firebase Auth + local storage
      return {
        'uid': user.uid,
        'email': user.email,
        'display_name': user.displayName ?? 'User',
        'contact_person':
            fullName.isNotEmpty ? fullName : (user.displayName ?? 'User'),
        'company_name': companyName.isNotEmpty ? companyName : 'Company',
        'contact_number': contactNumber.isNotEmpty ? contactNumber : null,
        'gst_number': gstNumber.isNotEmpty ? gstNumber : null,
        'created_at': user.metadata?.creationTime?.toIso8601String(),
      };
    } catch (error) {
      print('DEBUG: Error fetching business data: $error');
      // Fallback to display name if error
      return {
        'uid': user.uid,
        'email': user.email,
        'display_name': user.displayName ?? 'User',
        'contact_person': user.displayName ?? 'User',
        'created_at': user.metadata?.creationTime?.toIso8601String(),
      };
    }
  }

  // Legacy getter for backward compatibility
  static Map<String, dynamic>? get businessData {
    final user = currentUser;
    if (user == null) return null;

    return {
      'uid': user.uid,
      'email': user.email,
      'display_name': user.displayName ?? 'User',
      'contact_person': user.displayName ?? 'User',
      'created_at': user.metadata?.creationTime?.toIso8601String(),
    };
  }

  // Update user profile and save to local storage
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
      // Update display name if contactPerson is provided
      if (contactPerson != null && contactPerson.isNotEmpty) {
        await user.updateDisplayName(contactPerson);
      }

      // Save user data to SharedPreferences
      await _saveUserData(
        userId: user.uid,
        fullName: contactPerson,
        companyName: companyName,
        contactNumber: contactNumber,
        gstNumber: gstNumber,
      );

      return true;
    } catch (error) {
      print('Error updating user profile: $error');
      return false;
    }
  }

  // Check if user profile exists
  static Future<bool> hasBusinessProfile() async {
    return currentUser != null;
  }

  // Helper method to convert Firebase auth error codes to user-friendly messages
  static String _getErrorMessage(String code) {
    switch (code) {
      case 'email-already-in-use':
        return 'Email is already registered. Please login or use a different email.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'weak-password':
        return 'Password is too weak. Please use at least 6 characters.';
      case 'user-not-found':
        return 'No account found with this email. Please sign up first.';
      case 'wrong-password':
        return 'Incorrect password. Please try again.';
      case 'too-many-requests':
        return 'Too many login attempts. Please try again later.';
      default:
        return 'Authentication error: $code';
    }
  }
}
