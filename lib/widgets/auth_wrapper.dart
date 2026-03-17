import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/permission_service.dart';
import '../pages/login_page.dart';
import '../pages/home_page.dart';
import '../pages/onboarding_screen.dart';

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  bool _isFirstTime = true;
  bool _isCheckingFirstTime = true;
  bool _hasRequestedPermissions = false;

  @override
  void initState() {
    super.initState();
    _checkFirstTime();
  }

  Future<void> _checkFirstTime() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final hasSeenOnboarding = prefs.getBool('hasSeenOnboarding') ?? false;

      setState(() {
        _isFirstTime = !hasSeenOnboarding;
        _isCheckingFirstTime = false;
      });
    } catch (e) {
      // If SharedPreferences fails, assume first time
      setState(() {
        _isFirstTime = true;
        _isCheckingFirstTime = false;
      });
    }
  }

  Future<void> _requestPermissionsIfNeeded() async {
    if (!_hasRequestedPermissions) {
      _hasRequestedPermissions = true;
      // Wait a bit for the UI to settle before showing permission dialogs
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted) {
        await PermissionService.requestPermissionsOnStartup(context);
      }
    }
  }

  Future<void> _setOnboardingSeen() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('hasSeenOnboarding', true);
      setState(() {
        _isFirstTime = false;
      });
    } catch (e) {
      // If SharedPreferences fails, just continue
      setState(() {
        _isFirstTime = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // Show loading while checking if it's first time
    if (_isCheckingFirstTime) {
      return Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Company logo while loading
              Image.asset(
                'assets/images/jayco.png',
                width: 80,
                height: 80,
                errorBuilder: (context, error, stackTrace) {
                  return Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.business_center,
                      color: Colors.white,
                      size: 40,
                    ),
                  );
                },
              ),
              const SizedBox(height: 24),
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
              ),
            ],
          ),
        ),
      );
    }

    // Show onboarding for first-time users
    if (_isFirstTime) {
      return OnboardingScreen(
        onCompleted: _setOnboardingSeen,
      );
    }

    // Show auth flow for returning users
    return StreamBuilder<fb.User?>(
      stream: fb.FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // Show loading while checking auth state
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            backgroundColor: Colors.white,
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/images/jayco.png',
                    width: 80,
                    height: 80,
                    errorBuilder: (context, error, stackTrace) {
                      return Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.business_center,
                          color: Colors.white,
                          size: 40,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 24),
                  const CircularProgressIndicator(
                    valueColor:
                        AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
                  ),
                ],
              ),
            ),
          );
        }

        // Check if user is authenticated in Firebase
        if (snapshot.hasData && snapshot.data != null) {
          // Request permissions for authenticated users
          _requestPermissionsIfNeeded();
          return const HomePage();
        } else {
          // Firebase user not found, check if Supabase session exists (for Supabase-only accounts)
          final supabaseUser = Supabase.instance.client.auth.currentUser;
          if (supabaseUser != null) {
            print(
                'AuthWrapper: Firebase user not found, but Supabase user exists: ${supabaseUser.email}');
            // Request permissions for authenticated users
            _requestPermissionsIfNeeded();
            return const HomePage();
          }
          // No authentication in either Firebase or Supabase
          return const LoginPage();
        }
      },
    );
  }
}
