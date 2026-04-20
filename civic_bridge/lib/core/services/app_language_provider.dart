import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'tts_service.dart';

class AppLanguageOption {
  const AppLanguageOption({
    required this.label,
    required this.code,
    required this.locale,
  });

  final String label;
  final String code;
  final String locale;
}

class AppLanguageProvider extends ChangeNotifier {
  static const String _storageKey = 'selected_language_code';

  static const List<AppLanguageOption> supportedLanguages = <AppLanguageOption>[
    AppLanguageOption(label: 'English', code: 'en', locale: 'en-IN'),
    AppLanguageOption(label: 'Hindi', code: 'hi', locale: 'hi-IN'),
    AppLanguageOption(label: 'Marathi', code: 'mr', locale: 'mr-IN'),
    AppLanguageOption(label: 'Bengali', code: 'bn', locale: 'bn-IN'),
    AppLanguageOption(label: 'Tamil', code: 'ta', locale: 'ta-IN'),
  ];

  String _languageCode = 'en';

  String get languageCode => _languageCode;

  Locale get locale => Locale(_languageCode);

  String get ttsLocale => _optionFor(_languageCode).locale;

  AppLanguageOption get selectedOption => _optionFor(_languageCode);

  Future<void> initialize() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? storedLanguage = prefs.getString(_storageKey);

    if (storedLanguage != null && _isSupported(storedLanguage)) {
      _languageCode = storedLanguage;
    }

    await TtsService().setLanguage(ttsLocale);
  }

  Future<void> setLanguage(String languageCode) async {
    if (!_isSupported(languageCode) || languageCode == _languageCode) {
      return;
    }

    _languageCode = languageCode;

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, languageCode);
    await TtsService().setLanguage(ttsLocale);
    notifyListeners();
  }

  bool _isSupported(String languageCode) {
    return supportedLanguages.any((option) => option.code == languageCode);
  }

  AppLanguageOption _optionFor(String languageCode) {
    return supportedLanguages.firstWhere(
      (option) => option.code == languageCode,
      orElse: () => supportedLanguages.first,
    );
  }
}
