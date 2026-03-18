import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'firebase_options.dart';
import 'config/supabase_config.dart';
import 'widgets/auth_wrapper.dart';
import 'theme/app_theme.dart';
import 'services/api_service.dart';
import 'services/auth_service.dart';
import 'services/billing_service.dart';
import 'services/theme_service.dart';
import 'services/notification_service.dart';
import 'services/translation_service.dart';
import 'services/local_storage_service.dart';
import 'services/permission_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase FIRST (required by document/folder services)
  try {
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );

    // Ensure a Supabase session exists for RLS/auth.uid()-based policies.
    if (Supabase.instance.client.auth.currentSession == null) {
      await Supabase.instance.client.auth.signInAnonymously();
    }
  } catch (e) {
    debugPrint('Supabase initialization warning: $e');
  }

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // Initialize auth and restore sessions on app startup
    await AuthService.initializeAuth();
  } catch (e) {
    debugPrint('Firebase initialization warning: $e');
  }

  // Initialize non-critical services without blocking app launch.
  ApiService.initialize();

  // Initialize local storage for offline functionality
  try {
    await LocalStorageService.initialize();
  } catch (e) {
    debugPrint('LocalStorage initialization warning: $e');
  }

  if (!kIsWeb) {
    try {
      await BillingService.initialize();
    } catch (e) {
      debugPrint('Billing initialization warning: $e');
    }
  }
  try {
    await ThemeService().initialize();
  } catch (e) {
    debugPrint('Theme initialization warning: $e');
  }
  try {
    await NotificationService().initialize();
  } catch (e) {
    debugPrint('Notification initialization warning: $e');
  }
  try {
    await TranslationService().initialize();
  } catch (e) {
    debugPrint('Translation initialization warning: $e');
  }

  // Clear "only for now" permission preferences on app startup
  // This ensures users are asked again on new sessions
  try {
    await _clearTemporaryPermissions();
  } catch (e) {
    debugPrint('Permission reset warning: $e');
  }

  runApp(const MyApp());
}

/// Clear temporary "only for now" permission state on app startup
/// This ensures users are asked again on new application sessions
Future<void> _clearTemporaryPermissions() async {
  try {
    final prefs = await SharedPreferences.getInstance();

    // List of permission keys to check
    const List<String> permissionKeys = [
      PermissionService.storagePermKey,
      PermissionService.cameraPermKey,
    ];

    // Clear "denied" preferences (false = user chose "Only for Now" or denied)
    // Don't clear "Always Allow" (true = user chose "Always Allow")
    for (var key in permissionKeys) {
      final value = prefs.getBool(key);
      // If permission was explicitly denied/deferred, reset it on new app launch
      if (value == false) {
        await prefs.remove(key);
        debugPrint('DEBUG PERM: Reset temporary permission state: $key');
      }
    }
  } catch (e) {
    debugPrint('Error clearing temporary permissions: $e');
  }
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final ThemeService _themeService = ThemeService();

  @override
  void initState() {
    super.initState();
    _themeService.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _themeService.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Jayco',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme.copyWith(
        textTheme: GoogleFonts.interTextTheme(),
      ),
      darkTheme: AppTheme.darkTheme.copyWith(
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme),
      ),
      themeMode: _themeService.themeMode,
      home: const AuthWrapper(),
    );
  }
}
