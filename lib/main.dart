import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:firebase_core/firebase_core.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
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
import 'services/preferences_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize Supabase FIRST (just client setup, no auth yet)
  try {
    debugPrint('DEBUG INIT: Initializing Supabase client...');
    await Supabase.initialize(
      url: SupabaseConfig.supabaseUrl,
      anonKey: SupabaseConfig.supabaseAnonKey,
    );
    debugPrint('DEBUG INIT: ✓ Supabase client initialized');
  } catch (e) {
    debugPrint('ERROR INIT: Supabase initialization failed: $e');
  }

  // Initialize Firebase
  try {
    debugPrint('DEBUG INIT: Initializing Firebase...');
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    debugPrint('DEBUG INIT: ✓ Firebase initialized');

    // Initialize auth and restore sessions on app startup
    // This will handle Supabase sync after user is authenticated
    debugPrint('DEBUG INIT: Initializing Auth service...');
    await AuthService.initializeAuth();
    debugPrint('DEBUG INIT: ✓ Auth service initialized');
  } catch (e) {
    debugPrint('ERROR INIT: Firebase initialization failed: $e');
  }

  // Initialize non-critical services without blocking app launch.
  ApiService.initialize();

  // Initialize local storage for offline functionality
  try {
    await LocalStorageService.initialize();
  } catch (e) {
    debugPrint('LocalStorage initialization warning: $e');
  }

  // Initialize preferences service (local + Supabase sync)
  try {
    await PreferencesService().initialize();
    debugPrint('DEBUG INIT: ✓ Preferences service initialized');
  } catch (e) {
    debugPrint('Preferences service initialization warning: $e');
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

  runApp(const MyApp());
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
