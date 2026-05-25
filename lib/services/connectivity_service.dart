import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ConnectivityService {
  static final Connectivity _connectivity = Connectivity();
  static final SupabaseClient _supabase = Supabase.instance.client;

  /// Check if device has internet connectivity
  static Future<bool> hasInternetConnection() async {
    try {
      final result = await _connectivity.checkConnectivity();
      return result != ConnectivityResult.none;
    } catch (e) {
      print('ERROR: Connectivity check failed: $e');
      return false;
    }
  }

  /// Test Supabase connection with retry logic
  static Future<bool> testSupabaseConnection({int maxRetries = 3}) async {
    for (int i = 0; i < maxRetries; i++) {
      try {
        print(
            'DEBUG CONNECTIVITY: Testing Supabase connection (attempt ${i + 1}/$maxRetries)');

        // Check basic connectivity first
        final hasInternet = await hasInternetConnection();
        if (!hasInternet) {
          print('ERROR CONNECTIVITY: No internet connection');
          if (i < maxRetries - 1) {
            await Future.delayed(Duration(milliseconds: 500 * (i + 1)));
            continue;
          }
          return false;
        }

        // Try to get current user to verify Supabase connection
        final user = _supabase.auth.currentUser;
        if (user != null) {
          print(
              'DEBUG CONNECTIVITY: ✓ Supabase connection OK (user: ${user.email})');
          return true;
        }

        // Try a simple query if user exists
        try {
          await _supabase.from('business_documents').select().limit(1);
          print('DEBUG CONNECTIVITY: ✓ Supabase database query successful');
          return true;
        } catch (queryError) {
          print('DEBUG CONNECTIVITY: Database query failed: $queryError');
          if (i < maxRetries - 1) {
            // Wait before retry with exponential backoff
            final delayMs = 500 * (i + 1);
            print('DEBUG CONNECTIVITY: Retrying in ${delayMs}ms...');
            await Future.delayed(Duration(milliseconds: delayMs));
          }
        }
      } catch (e) {
        print(
            'ERROR CONNECTIVITY: Supabase test failed (attempt ${i + 1}): $e');
        if (i < maxRetries - 1) {
          await Future.delayed(Duration(milliseconds: 500 * (i + 1)));
        }
      }
    }

    print('ERROR CONNECTIVITY: All retry attempts failed');
    return false;
  }

  /// Get Supabase connection status message
  static Future<String> getConnectionStatusMessage() async {
    final hasInternet = await hasInternetConnection();
    if (!hasInternet) {
      return 'No internet connection. Please check your network.';
    }

    final supabaseOk = await testSupabaseConnection(maxRetries: 1);
    if (!supabaseOk) {
      return 'Unable to connect to server. Please try again later.';
    }

    return 'Connected';
  }

  /// Listen to connectivity changes
  static Stream<ConnectivityResult> getConnectivityStream() {
    return _connectivity.onConnectivityChanged;
  }
}
