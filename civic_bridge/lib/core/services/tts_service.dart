import 'package:flutter_tts/flutter_tts.dart';

class TtsService {
  TtsService._internal();

  static final TtsService _instance = TtsService._internal();

  factory TtsService() => _instance;

  final FlutterTts _flutterTts = FlutterTts();
  bool _isInitialized = false;
  String _currentLanguageCode = 'en';
  String _ttsLocale = 'en-IN';

  Future<void> setLanguage(String languageCode) async {
    await init(languageCode: languageCode);
  }

  Future<void> init({String languageCode = 'en-IN'}) async {
    _ttsLocale = languageCode;
    _currentLanguageCode = _languageCodeFromLocale(languageCode);

    try {
      await _flutterTts.setLanguage(_ttsLocale);
    } catch (_) {
      _ttsLocale = 'hi-IN';
      _currentLanguageCode = 'hi';
      await _flutterTts.setLanguage(_ttsLocale);
    }

    _isInitialized = true;
  }

  Future<void> speak(String text) async {
    if (!_isInitialized) {
      await init();
    }

    final String message = text.trim();
    if (message.isEmpty) {
      return;
    }

    await _flutterTts.stop();
    await _flutterTts.setSpeechRate(_calculateSpeechRate(_currentLanguageCode));
    await _flutterTts.setVolume(1.0);
    await _flutterTts.setPitch(1.0);
    await _flutterTts.speak(message);
  }

  Future<void> stop() async {
    await _flutterTts.stop();
  }

  double _calculateSpeechRate(String langCode) {
    switch (langCode) {
      case 'en':
        return 0.5;
      case 'hi':
        return 0.42;
      case 'mr':
        return 0.40;
      default:
        return 0.45;
    }
  }

  String _languageCodeFromLocale(String locale) {
    final String trimmed = locale.trim();
    if (trimmed.isEmpty) {
      return 'en';
    }

    final int separatorIndex = trimmed.indexOf('-');
    if (separatorIndex == -1) {
      return trimmed;
    }

    return trimmed.substring(0, separatorIndex);
  }
}
