import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart'; // NEW: Firebase Core Import
import 'firebase_options.dart'; // NEW: The file you generated via FlutterFire CLI

import 'core/services/app_language_provider.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/screens/login_screen.dart';
import 'features/news/providers/news_updates_provider.dart';
import 'features/saved/providers/saved_schemes_provider.dart';

Future<void> main() async {
  // Ensure Flutter engine is fully booted
  WidgetsFlutterBinding.ensureInitialized();

  // NEW: Initialize Firebase before booting up your other services
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // Existing App Initializations
  await EasyLocalization.ensureInitialized();
  
  final AppLanguageProvider languageProvider = AppLanguageProvider();
  await languageProvider.initialize();
  
  final SavedSchemesProvider savedSchemesProvider = SavedSchemesProvider();
  await savedSchemesProvider.initialize();
  
  final NewsUpdatesProvider newsUpdatesProvider = NewsUpdatesProvider();
  await newsUpdatesProvider.initialize();
  
  await NotificationService.instance.initialize();
  
  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('en'), Locale('hi'), Locale('mr')],
      path: 'assets/translations',
      fallbackLocale: const Locale('en'),
      useFallbackTranslations: true,
      saveLocale: true,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider<AppLanguageProvider>.value(
            value: languageProvider,
          ),
          ChangeNotifierProvider<SavedSchemesProvider>.value(
            value: savedSchemesProvider,
          ),
          ChangeNotifierProvider<NewsUpdatesProvider>.value(
            value: newsUpdatesProvider,
          ),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final AppLanguageProvider languageProvider = context.watch<AppLanguageProvider>();

    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      // Note: Assuming AppScrollBehavior() is defined in your theme files
      // scrollBehavior: const AppScrollBehavior(), 
      locale: languageProvider.locale,
      supportedLocales: context.supportedLocales,
      localizationsDelegates: context.localizationDelegates,
      home: const LoginScreen(),
    );
  }
}