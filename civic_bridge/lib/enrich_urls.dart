import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import 'firebase_options.dart';

const String _modelName = 'gemini-2.5-flash';
const Duration _delayBetweenCalls = Duration(seconds: 3);

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final String apiKey = _readGeminiApiKey();
  if (apiKey.trim().isEmpty) {
    print('[enrich_urls] Missing Gemini API key.');
    exitCode = 1;
    return;
  }

  final GenerativeModel model = GenerativeModel(
    model: _modelName,
    apiKey: apiKey,
    generationConfig: GenerationConfig(
      temperature: 0,
      maxOutputTokens: 64,
    ),
  );

  final QuerySnapshot<Map<String, dynamic>> snapshot = await FirebaseFirestore
      .instance
      .collection('schemes')
      .get();

  print('[enrich_urls] Fetched ${snapshot.docs.length} scheme documents.');

  int updatedCount = 0;
  int skippedCount = 0;
  int failedCount = 0;

  for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snapshot.docs) {
    final Map<String, dynamic> data = doc.data();
    final String existingOfficialUrl = _firstNonEmptyString(
      data,
      <String>['official_url'],
    );
    final String schemeName = _schemeNameFromDocument(doc.id, data);

    if (existingOfficialUrl.isNotEmpty) {
      skippedCount += 1;
      print(
        '[enrich_urls] Skipping ${doc.id} ($schemeName) - official_url already exists.',
      );
      continue;
    }

    print('[enrich_urls] Fetching official URL for "$schemeName"...');

    try {
      final String prompt =
          "You are a data assistant. Provide ONLY the official application website URL for the Indian Government scheme named '$schemeName'. Return nothing but the raw URL string (e.g., https://pmkisan.gov.in/). If you cannot find an exact URL, return 'https://www.myscheme.gov.in/'.";

      final GenerateContentResponse response = await model.generateContent([
        Content.text(prompt),
      ]);

      final String resolvedUrl = _normalizeUrl(
        response.text?.trim() ?? '',
      );
      final String officialUrl = resolvedUrl.isEmpty
          ? 'https://www.myscheme.gov.in/'
          : resolvedUrl;

      await doc.reference.update(<String, dynamic>{
        'official_url': officialUrl,
      });

      updatedCount += 1;
      print('[enrich_urls] Updated ${doc.id} -> $officialUrl');
    } catch (error, stackTrace) {
      failedCount += 1;
      print('[enrich_urls] Failed for ${doc.id} ($schemeName): $error');
      print(stackTrace);
    } finally {
      await Future.delayed(_delayBetweenCalls);
    }
  }

  print(
    '[enrich_urls] Done. Updated: $updatedCount, Skipped: $skippedCount, Failed: $failedCount',
  );
}

String _readGeminiApiKey() {
  const String dartDefineKey = String.fromEnvironment('GEMINI_API_KEY');
  if (dartDefineKey.trim().isNotEmpty) {
    return dartDefineKey;
  }

  return Platform.environment['GEMINI_API_KEY'] ?? '';
}

String _schemeNameFromDocument(
  String documentId,
  Map<String, dynamic> data,
) {
  final String name = _firstNonEmptyString(data, <String>[
    'name',
    'schemeName',
    'title',
  ]);

  return name.isNotEmpty ? name : documentId;
}

String _firstNonEmptyString(
  Map<String, dynamic> source,
  List<String> keys,
) {
  for (final String key in keys) {
    final String value = source[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) {
      return value;
    }
  }

  return '';
}

String _normalizeUrl(String rawText) {
  String text = rawText.trim();
  if (text.isEmpty) {
    return '';
  }

  if (text.startsWith('```')) {
    final int firstNewline = text.indexOf('\n');
    final int lastFence = text.lastIndexOf('```');
    if (firstNewline != -1 && lastFence > firstNewline) {
      text = text.substring(firstNewline + 1, lastFence).trim();
    }
  }

  text = text.replaceAll('"', '').replaceAll("'", '').replaceAll('`', '').trim();

  final RegExpMatch? urlMatch = RegExp(
    r'https?:\/\/[^\s<>()"]+',
    caseSensitive: false,
  ).firstMatch(text);

  if (urlMatch != null) {
    return urlMatch.group(0)?.trim() ?? '';
  }

  if (text.startsWith('http://') || text.startsWith('https://')) {
    return text;
  }

  return '';
}