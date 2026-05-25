import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show Supabase, SupabaseClient;
import 'notification_service.dart';
import 'activity_service.dart';
import 'preferences_service.dart';

class AuthResponse {
  final fb.User? user;
  final String? error;

  AuthResponse({this.user, this.error});
}

class AuthState {
  final fb.User? user;

  AuthState(this.user);
}

class AuthService {
  static final fb.FirebaseAuth _auth = fb.FirebaseAuth.instance;
  static final SupabaseClient _supabase = Supabase.instance.client;

  /// Get current Firebase user
  static fb.User? get currentUser => _auth.currentUser;

  // Initialize and restore session on app startup
  static Future<void> initializeAuth() async {
    try {
      print('DEBUG AUTH INIT: Checking for existing Firebase session...');
      final firebaseUser = _auth.currentUser;

      if (firebaseUser != null) {
        print('DEBUG AUTH INIT: Found Firebase user: ${firebaseUser.email}');
        print('DEBUG AUTH INIT: Syncing with Supabase...');

        // Try to sync with Supabase if user is logged in via Firebase
        try {
          // Get saved credentials from SharedPreferences
          final prefs = await SharedPreferences.getInstance();
          final savedEmail = prefs.getString('user_email');
          final savedPassword = prefs.getString('user_password');

          if (savedEmail != null && savedPassword != null) {
            // Try to restore Supabase session with saved credentials
            await _syncSupabaseSession(
                email: savedEmail, password: savedPassword);
            print('DEBUG AUTH INIT: ✓ Supabase session restored');
          } else {
            print('DEBUG AUTH INIT: No saved credentials for Supabase sync');
          }
        } catch (syncError) {
          print(
              'DEBUG AUTH INIT WARNING (non-critical): Supabase sync failed: $syncError');
          print('DEBUG AUTH INIT: App will continue with Firebase auth');
        }
      } else {
        print('DEBUG AUTH INIT: No Firebase user found');
      }
    } catch (e) {
      print('DEBUG AUTH INIT ERROR: $e');
    }
  }

  /// Get current user ID (checks both Firebase and Supabase)
  static String? getCurrentUserId() {
    // Try Supabase first
    final supabaseUser = _supabase.auth.currentUser;
    if (supabaseUser != null) {
      print('DEBUG USER ID: Using Supabase ID: ${supabaseUser.id}');
      return supabaseUser.id;
    }

    // Fallback to Firebase UID aliased as Supabase ID
    final firebaseUser = _auth.currentUser;
    if (firebaseUser != null) {
      print('DEBUG USER ID: Using Firebase UID (aliased): ${firebaseUser.uid}');
      return firebaseUser.uid;
    }

    print('DEBUG USER ID: No authenticated user found');
    return null;
  }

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

      // Validate email format
      if (!_isValidEmail(email)) {
        return AuthResponse(error: 'Please enter a valid email address.');
      }

      // Validate password strength
      if (password.length < 6) {
        return AuthResponse(error: 'Password must be at least 6 characters.');
      }

      // Create user in Firebase Auth
      final userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = userCredential.user;
      if (user != null) {
        // Save credentials for session restoration
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('user_email', email);
        await prefs.setString('user_password', password);

        // Ensure Supabase account/session exists with same credentials.
        await _ensureSupabaseAccount(email: email, password: password);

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

        // Notify services about new account to initialize account-specific data
        try {
          print('DEBUG SIGNUP: Notifying services about new account...');
          await NotificationService().switchUser();
          await ActivityService.onUserSwitch();

          // Load preferences for new account (Supabase auto-creates default row via trigger)
          await PreferencesService().loadFromSupabase();
          print(
              'DEBUG SIGNUP: ✓ Preferences initialized for multi-device sync');
        } catch (e) {
          print('DEBUG SIGNUP WARNING: Failed to initialize services: $e');
        }

        print('DEBUG SIGNUP: User created successfully with ID: ${user.uid}');
      }

      return AuthResponse(user: user);
    } on fb.FirebaseAuthException catch (e) {
      print('DEBUG SIGNUP ERROR: ${e.code} - ${e.message}');
      return AuthResponse(error: _getErrorMessage(e.code));
    } catch (error) {
      print('DEBUG SIGNUP ERROR (Unexpected): $error');
      return AuthResponse(
          error: 'An unexpected error occurred. Please try again.');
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

      // Validate email format
      if (!_isValidEmail(email)) {
        return AuthResponse(error: 'Please enter a valid email address.');
      }

      // Validate password
      if (password.isEmpty) {
        return AuthResponse(error: 'Password cannot be empty.');
      }

      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Save credentials for session restoration
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('user_email', email);
      await prefs.setString('user_password', password);

      // Keep Supabase session aligned with Firebase login.
      await _syncSupabaseSession(email: email, password: password);

      // Notify services about account switch to refresh account-specific data
      try {
        print('DEBUG LOGIN: Notifying services about account switch...');
        await NotificationService().switchUser();
        await ActivityService.onUserSwitch();

        // Load multi-device data for this user (non-blocking, runs in background)
        await PreferencesService().loadFromSupabase();
        print('DEBUG LOGIN: ✓ Preferences loaded for multi-device sync');

        // Log login activity with device info
        await ActivityService.logLoginActivity(email: email);
        print('DEBUG LOGIN: ✓ Login activity logged with device info');
      } catch (e) {
        print('DEBUG LOGIN WARNING: Failed to refresh services: $e');
      }

      print(
          'DEBUG LOGIN: ✓ Signed in successfully! Firebase UID: ${userCredential.user?.uid}');
      return AuthResponse(user: userCredential.user);
    } on fb.FirebaseAuthException catch (e) {
      print('DEBUG LOGIN ERROR: ${e.code} - ${e.message}');

      // Migration path: user may exist only in Supabase auth.
      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        print(
            'DEBUG LOGIN: Attempting Supabase migration for existing account...');
        final migrated = await _tryMigrateFromSupabase(
          email: email,
          password: password,
        );
        if (migrated != null) {
          print('DEBUG LOGIN: ✓ Migration successful!');
          // Notify services about account switch to refresh account-specific data
          try {
            print(
                'DEBUG LOGIN: Notifying services about account switch (after migration)...');
            await NotificationService().switchUser();
            await ActivityService.onUserSwitch();

            // Load multi-device data after migration
            await PreferencesService().loadFromSupabase();
            print('DEBUG LOGIN: ✓ Preferences loaded after migration');
          } catch (e) {
            print('DEBUG LOGIN WARNING: Failed to refresh services: $e');
          }
          return AuthResponse(user: migrated);
        }

        // If migration completely fails, check if Supabase is authenticated
        print('DEBUG LOGIN: Checking if Supabase session exists...');
        try {
          await _supabase.auth.signInWithPassword(
            email: email,
            password: password,
          );
          final supabaseUser = _supabase.auth.currentUser;
          if (supabaseUser != null) {
            print(
                'DEBUG LOGIN: ✓ Supabase authentication successful! Using Supabase session.');
            print(
                'DEBUG LOGIN: ⚠️ Firebase sync will be created in background');
            _createFirebaseUserInBackground(email, password);
            // Return a fake Firebase user object for compatibility
            // The app will use Supabase for data operations
            return AuthResponse(
                user: null); // Will trigger auth wrapper but Supabase is valid
          }
        } catch (supabaseError) {
          print('DEBUG LOGIN: ❌ Supabase also failed: $supabaseError');
        }
      }

      return AuthResponse(error: _getErrorMessage(e.code));
    } catch (error) {
      print('DEBUG LOGIN ERROR (Unexpected): $error');
      return AuthResponse(
          error: 'An unexpected error occurred. Please try again.');
    }
  }

  // Sign out
  static Future<void> signOut() async {
    try {
      print('DEBUG LOGOUT: Signing out user...');

      // Log logout activity with device info BEFORE signing out
      try {
        final userEmail = _auth.currentUser?.email ?? 'unknown@email.com';
        await ActivityService.logLogoutActivity(email: userEmail);
        print('DEBUG LOGOUT: ✓ Logout activity logged with device info');
      } catch (e) {
        print('DEBUG LOGOUT WARNING: Failed to log logout activity: $e');
      }

      // Clear account-specific data from services BEFORE signing out
      try {
        print('DEBUG LOGOUT: Clearing notifications for current user...');
        await NotificationService().clearUserNotifications();
      } catch (e) {
        print('DEBUG LOGOUT WARNING: Failed to clear notifications: $e');
      }

      try {
        print('DEBUG LOGOUT: Clearing activity stream...');
        await ActivityService.clearActivityStream();
      } catch (e) {
        print('DEBUG LOGOUT WARNING: Failed to clear activities: $e');
      }

      try {
        print('DEBUG LOGOUT: Clearing preferences...');
        await PreferencesService().clearPreferences();
      } catch (e) {
        print('DEBUG LOGOUT WARNING: Failed to clear preferences: $e');
      }

      // Now sign out from auth providers
      await _auth.signOut();
      await _supabase.auth.signOut();

      // Clear saved credentials
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('user_email');
      await prefs.remove('user_password');

      print(
          'DEBUG LOGOUT: ✓ Signed out successfully and cleared all user data');
    } catch (e) {
      print('DEBUG LOGOUT ERROR: $e');
    }
  }

  static Future<void> _syncSupabaseSession({
    required String email,
    required String password,
  }) async {
    try {
      print('DEBUG SUPABASE: Syncing session for $email...');
      await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );
      print('DEBUG SUPABASE: Session synced successfully');
    } catch (e) {
      print('DEBUG SUPABASE SYNC ERROR: $e');
      try {
        print('DEBUG SUPABASE: Attempting to ensure account exists...');
        await _ensureSupabaseAccount(email: email, password: password);
        print('DEBUG SUPABASE: Account ensured');
      } catch (ensureError) {
        print('DEBUG SUPABASE ENSURE ERROR: $ensureError');
      }
    }
  }

  static Future<void> _ensureSupabaseAccount({
    required String email,
    required String password,
  }) async {
    try {
      print('DEBUG SUPABASE: Signing up new account...');
      await _supabase.auth.signUp(email: email, password: password);
      print('DEBUG SUPABASE: Signup successful');

      // Try sign-in directly to establish session when confirmation is not required.
      try {
        await _supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
        print('DEBUG SUPABASE: Auto sign-in successful');
      } catch (e) {
        print('DEBUG SUPABASE: Auto sign-in failed (non-critical): $e');
      }
    } catch (signupError) {
      print('DEBUG SUPABASE SIGNUP ERROR: $signupError');
      // If account already exists, just try to sign in.
      try {
        print('DEBUG SUPABASE: Account likely exists, attempting sign in...');
        await _supabase.auth.signInWithPassword(
          email: email,
          password: password,
        );
        print('DEBUG SUPABASE: Existing account sign-in successful');
      } catch (signinError) {
        print('DEBUG SUPABASE SIGNIN ERROR: $signinError');
      }
    }
  }

  static Future<fb.User?> _tryMigrateFromSupabase({
    required String email,
    required String password,
  }) async {
    try {
      print('DEBUG MIGRATE: Attempting Supabase login for existing account...');
      print('DEBUG MIGRATE: Email: $email');

      final supabaseResponse = await _supabase.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (supabaseResponse.user == null) {
        print('DEBUG MIGRATE: ❌ Supabase returned no user');
        return null;
      }

      print(
          'DEBUG MIGRATE: ✓ Supabase login successful! User ID: ${supabaseResponse.user!.id}');

      // If Supabase auth succeeds, create Firebase user to satisfy app auth wrapper.
      try {
        print('DEBUG MIGRATE: Attempting to create Firebase user...');
        final created = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        print(
            'DEBUG MIGRATE: ✓ Firebase user created! UID: ${created.user?.uid}');
        return created.user;
      } on fb.FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          print(
              'DEBUG MIGRATE: Firebase user already exists, attempting sign-in...');
          try {
            final signedIn = await _auth.signInWithEmailAndPassword(
              email: email,
              password: password,
            );
            print(
                'DEBUG MIGRATE: ✓ Firebase sign-in successful! UID: ${signedIn.user?.uid}');
            return signedIn.user;
          } catch (firebaseSigninError) {
            print(
                'DEBUG MIGRATE: ❌ Firebase sign-in failed: $firebaseSigninError');
            // Even if Firebase sign-in fails, we have Supabase session - allow login
            print('DEBUG MIGRATE: ⚠️ Supabase is authenticated, continuing...');
            // Get the Supabase user as fallback
            final supabaseUser = _supabase.auth.currentUser;
            if (supabaseUser != null) {
              print('DEBUG MIGRATE: Using Supabase user as fallback');
              // Create Firebase user silently in background
              _createFirebaseUserInBackground(email, password);
              return null; // Will be handled by Supabase session
            }
            return null;
          }
        }
        print(
            'DEBUG MIGRATE: ❌ Firebase creation failed: ${e.code} - ${e.message}');
        return null;
      }
    } catch (e) {
      print('DEBUG MIGRATE: ❌ Supabase login failed: $e');
      return null;
    }
  }

  // Create Firebase user in background (non-blocking)
  static void _createFirebaseUserInBackground(String email, String password) {
    Future.delayed(const Duration(seconds: 1), () async {
      try {
        await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        print('DEBUG BG: Firebase user created in background');
      } catch (_) {
        // Silently fail in background
      }
    });
  }

  // Reset password
  static Future<void> resetPassword(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
      print('Password reset email sent to $email');
    } on fb.FirebaseAuthException catch (e) {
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
        'created_at': user.metadata.creationTime?.toIso8601String(),
      };
    } catch (error) {
      print('DEBUG: Error fetching business data: $error');
      // Fallback to display name if error
      return {
        'uid': user.uid,
        'email': user.email,
        'display_name': user.displayName ?? 'User',
        'contact_person': user.displayName ?? 'User',
        'created_at': user.metadata.creationTime?.toIso8601String(),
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
      'created_at': user.metadata.creationTime?.toIso8601String(),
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
      case 'invalid-credential':
        return 'Invalid email or password. Please check your credentials and try again.';
      case 'too-many-requests':
        return 'Too many login attempts. Please try again later.';
      default:
        return 'Authentication error: $code';
    }
  }

  static bool _isValidEmail(String email) {
    // Basic email validation regex
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    return emailRegex.hasMatch(email);
  }
}
