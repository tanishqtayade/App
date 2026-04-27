import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:google_generative_ai/google_generative_ai.dart';

import 'firebase_options.dart';

const String _modelName = 'gemini-2.5-flash';
const Duration _delayBetweenCalls = Duration(seconds: 5);
const Duration _rateLimitDelay = Duration(seconds: 45);

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  final String apiKey = _readGeminiApiKey();
  if (apiKey.trim().isEmpty) {
    print('[enrich_database] Missing Gemini API key.');
    exitCode = 1;
    return;
  }

  final GenerativeModel model = GenerativeModel(
    model: _modelName,
    apiKey: apiKey,
    generationConfig: GenerationConfig(
      temperature: 0,
      responseMimeType: 'application/json',
      maxOutputTokens: 256,
    ),
  );

  final QuerySnapshot<Map<String, dynamic>> snapshot = await FirebaseFirestore
      .instance
      .collection('schemes')
      .get();

  print('[enrich_database] Fetched ${snapshot.docs.length} scheme documents.');

  int updatedCount = 0;
  int skippedCount = 0;
  int failedCount = 0;

  for (final QueryDocumentSnapshot<Map<String, dynamic>> doc in snapshot.docs) {
    final Map<String, dynamic> data = doc.data();
    final String schemeName = _schemeNameFromDocument(doc.id, data);
    final String ministry = _ministryFromDocument(data);
    final String officialUrl = _firstNonEmptyString(data, <String>['official_url']);
    final String howToApply = _firstNonEmptyString(data, <String>['how_to_apply']);
    final String section = _firstNonEmptyString(data, <String>['section']);
    final bool needsSectionTag = section.trim().isEmpty;

    if (officialUrl.isNotEmpty && howToApply.isNotEmpty && !needsSectionTag) {
      skippedCount += 1;
      print(
        '[enrich_database] Skipping ${doc.id} ($schemeName) - all fields already exist.',
      );
      await Future.delayed(_delayBetweenCalls);
      continue;
    }

    if (officialUrl.isNotEmpty && howToApply.isNotEmpty && needsSectionTag) {
      await doc.reference.set(
        <String, dynamic>{
          'section': 'Central',
        },
        SetOptions(merge: true),
      );

      updatedCount += 1;
      print(
        '[enrich_database] Backfilled section=Central for ${doc.id} ($schemeName).',
      );
      await Future.delayed(_delayBetweenCalls);
      continue;
    }

    print(
      '[enrich_database] Enriching ${doc.id} ($schemeName) under "$ministry"...',
    );

    try {
      final String prompt =
          "You are a data assistant for Indian Government schemes. For the scheme '$schemeName' under the '$ministry', provide the official application URL and a brief, 1-sentence instruction on how to apply. Return strictly this JSON format: {\"official_url\": \"https://...\", \"how_to_apply\": \"...\"}. If the exact URL is unknown, use 'https://www.myscheme.gov.in/'.";

      late final GenerateContentResponse response;
      while (true) {
        try {
          response = await model.generateContent([
            Content.text(prompt),
          ]);
          break;
        } catch (error) {
          if (_isRateLimitError(error)) {
            print(
              '[enrich_database] Rate limit hit for ${doc.id} ($schemeName). Waiting 45 seconds before retrying...',
            );
            await Future.delayed(_rateLimitDelay);
            continue;
          }

          rethrow;
        }
      }

      final Map<String, dynamic> parsed = _parseJsonObject(response.text ?? '');
      final String resolvedOfficialUrl = _normalizeField(
        parsed['official_url'],
        fallback: 'https://www.myscheme.gov.in/',
      );
      final String resolvedHowToApply = _normalizeField(
        parsed['how_to_apply'],
        fallback: 'Visit the official website and follow the application instructions.',
      );

      await doc.reference.set(
        <String, dynamic>{
          'official_url': resolvedOfficialUrl,
          'how_to_apply': resolvedHowToApply,
          if (needsSectionTag) 'section': 'Central',
        },
        SetOptions(merge: true),
      );

      updatedCount += 1;
      print(
        '[enrich_database] Updated ${doc.id} -> official_url=$resolvedOfficialUrl',
      );
    } on FormatException catch (error, stackTrace) {
      failedCount += 1;
      print('[enrich_database] JSON parsing failed for ${doc.id}: $error');
      print(stackTrace);
    } catch (error, stackTrace) {
      failedCount += 1;
      print('[enrich_database] Failed for ${doc.id} ($schemeName): $error');
      print(stackTrace);
    } finally {
      await Future.delayed(_delayBetweenCalls);
    }
  }

  print(
    '[enrich_database] Done. Updated: $updatedCount, Skipped: $skippedCount, Failed: $failedCount',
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
  return _firstNonEmptyString(data, <String>[
        'name',
        'scheme_name',
        'schemeName',
        'title',
      ])
      .trim()
      .ifEmpty(documentId);
}

String _ministryFromDocument(Map<String, dynamic> data) {
  return _firstNonEmptyString(data, <String>[
        'ministry',
        'ministry_name',
        'department',
        'nodal_ministry',
        'nodalMinistry',
      ])
      .trim()
      .ifEmpty('Unknown Ministry');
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

Map<String, dynamic> _parseJsonObject(String responseText) {
  String text = responseText.trim();
  if (text.isEmpty) {
    throw const FormatException('Gemini returned an empty response.');
  }

  if (text.startsWith('```')) {
    final int firstNewline = text.indexOf('\n');
    final int lastFence = text.lastIndexOf('```');
    if (firstNewline != -1 && lastFence > firstNewline) {
      text = text.substring(firstNewline + 1, lastFence).trim();
    }
  }

  final dynamic decoded = jsonDecode(text);
  if (decoded is Map<String, dynamic>) {
    return decoded;
  }

  if (decoded is Map) {
    return Map<String, dynamic>.from(decoded);
  }

  throw const FormatException('Gemini response was not a JSON object.');
}

String _normalizeField(dynamic value, {required String fallback}) {
  final String text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

bool _isRateLimitError(Object error) {
  final String message = error.toString().toLowerCase();
  return message.contains('quota exceeded') || message.contains('429');
}

extension on String {
  String ifEmpty(String fallback) {
    return trim().isEmpty ? fallback : this;
  }
}