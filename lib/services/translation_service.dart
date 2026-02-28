import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class LanguageInfo {
  final String code;
  final String name;
  final String nativeName;

  const LanguageInfo({
    required this.code,
    required this.name,
    required this.nativeName,
  });
}

class TranslationService extends ChangeNotifier {
  static final TranslationService _instance = TranslationService._internal();
  factory TranslationService() => _instance;
  TranslationService._internal();

  // Supported languages
  static const List<LanguageInfo> supportedLanguages = [
    LanguageInfo(code: 'en', name: 'English', nativeName: 'English'),
    LanguageInfo(code: 'hi', name: 'Hindi', nativeName: 'हिन्दी'),
    LanguageInfo(code: 'es', name: 'Spanish', nativeName: 'Español'),
    LanguageInfo(code: 'fr', name: 'French', nativeName: 'Français'),
    LanguageInfo(code: 'de', name: 'German', nativeName: 'Deutsch'),
    LanguageInfo(code: 'zh', name: 'Chinese', nativeName: '中文'),
    LanguageInfo(code: 'ja', name: 'Japanese', nativeName: '日本語'),
    LanguageInfo(code: 'ko', name: 'Korean', nativeName: '한국어'),
    LanguageInfo(code: 'ar', name: 'Arabic', nativeName: 'العربية'),
    LanguageInfo(code: 'pt', name: 'Portuguese', nativeName: 'Português'),
    LanguageInfo(code: 'ru', name: 'Russian', nativeName: 'Русский'),
    LanguageInfo(code: 'ta', name: 'Tamil', nativeName: 'தமிழ்'),
    LanguageInfo(code: 'te', name: 'Telugu', nativeName: 'తెలుగు'),
    LanguageInfo(code: 'mr', name: 'Marathi', nativeName: 'मराठी'),
    LanguageInfo(code: 'bn', name: 'Bengali', nativeName: 'বাংলা'),
    LanguageInfo(code: 'gu', name: 'Gujarati', nativeName: 'ગુજરાતી'),
    LanguageInfo(code: 'kn', name: 'Kannada', nativeName: 'ಕನ್ನಡ'),
    LanguageInfo(code: 'ml', name: 'Malayalam', nativeName: 'മലയാളം'),
    LanguageInfo(code: 'pa', name: 'Punjabi', nativeName: 'ਪੰਜਾਬੀ'),
  ];

  String _currentLanguageCode = 'en';
  final Map<String, String> _translationCache = {};
  bool _isTranslating = false;

  String get currentLanguageCode => _currentLanguageCode;
  LanguageInfo get currentLanguage => supportedLanguages.firstWhere(
        (l) => l.code == _currentLanguageCode,
        orElse: () => supportedLanguages.first,
      );
  bool get isTranslating => _isTranslating;

  Future<void> initialize() async {
    await _loadLanguagePreference();
  }

  Future<void> _loadLanguagePreference() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _currentLanguageCode = prefs.getString('app_language') ?? 'en';
      notifyListeners();
    } catch (e) {
      debugPrint('Error loading language preference: $e');
    }
  }

  Future<void> setLanguage(String languageCode) async {
    if (_currentLanguageCode == languageCode) return;

    _currentLanguageCode = languageCode;
    _translationCache.clear(); // Clear cache when language changes
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('app_language', languageCode);
    } catch (e) {
      debugPrint('Error saving language preference: $e');
    }
  }

  /// Translate text using Google Translate API (free tier via unofficial endpoint)
  /// For production, you should use the official Google Cloud Translation API with an API key
  Future<String> translate(String text) async {
    if (_currentLanguageCode == 'en' || text.isEmpty) {
      return text;
    }

    // Check cache first
    final cacheKey = '${_currentLanguageCode}_$text';
    if (_translationCache.containsKey(cacheKey)) {
      return _translationCache[cacheKey]!;
    }

    try {
      _isTranslating = true;
      notifyListeners();

      // Using Google Translate free API endpoint
      final url = Uri.parse(
        'https://translate.googleapis.com/translate_a/single'
        '?client=gtx'
        '&sl=en'
        '&tl=$_currentLanguageCode'
        '&dt=t'
        '&q=${Uri.encodeComponent(text)}',
      );

      final response = await http.get(url).timeout(
            const Duration(seconds: 5),
            onTimeout: () => http.Response('[]', 408),
          );

      if (response.statusCode == 200) {
        final jsonResponse = jsonDecode(response.body);
        if (jsonResponse is List && jsonResponse.isNotEmpty) {
          final translations = jsonResponse[0];
          if (translations is List) {
            final translatedText = translations
                .where((t) => t is List && t.isNotEmpty)
                .map((t) => t[0].toString())
                .join('');

            if (translatedText.isNotEmpty) {
              _translationCache[cacheKey] = translatedText;
              return translatedText;
            }
          }
        }
      }
      return text; // Return original if translation fails
    } catch (e) {
      debugPrint('Translation error: $e');
      return text;
    } finally {
      _isTranslating = false;
      notifyListeners();
    }
  }

  /// Batch translate multiple texts
  Future<Map<String, String>> translateBatch(List<String> texts) async {
    final results = <String, String>{};
    for (final text in texts) {
      results[text] = await translate(text);
    }
    return results;
  }

  /// Clear translation cache
  void clearCache() {
    _translationCache.clear();
  }
}

/// Extension to make translation easier in widgets
extension TranslationExtension on String {
  Future<String> tr() async {
    return TranslationService().translate(this);
  }
}
