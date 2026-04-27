import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';

import '../../firebase_options.dart';

// ---------------------------------------------------------------------------
// Configuration — adjust these per run
// ---------------------------------------------------------------------------


/// The PDF asset to process. Change this for each new PDF.
const String _kPdfAssetPath =
    'assets/Raus-PRE-COMPASS-2025-GOVERNMENT-SCHEMES.pdf';

/// Gemini model. gemini-2.5-flash is the current stable workhorse (2026).
const String _kModelName = 'gemini-2.5-flash';

/// Smaller chunks = more granular extraction = fewer missed sub-schemes.
const int _kPagesPerChunk = 2;

/// Firestore batch write hard limit.
const int _kFirestoreBatchLimit = 500;

/// 15-second throttle → 4 RPM, well under the free-tier 15 RPM ceiling.
/// Also gives Gemini time to "reason" through dense eligibility rules.
const Duration _kDelayBetweenChunks = Duration(seconds: 15);

/// Page range to process (0-indexed). Pages 0-4 are typically ToC / intro.
const int _kStartPageIndex = 4; // → PDF page 5
const int _kEndPageIndex = 82; // → PDF page 83

// ---------------------------------------------------------------------------
// Entry point
// ---------------------------------------------------------------------------

Future<void> main(List<String> args) async {
  await PdfToFirestorePipeline.run();
}

// ---------------------------------------------------------------------------
// Pipeline
// ---------------------------------------------------------------------------

class PdfToFirestorePipeline {
  const PdfToFirestorePipeline._();

  // =========================================================================
  // PUBLIC API
  // =========================================================================

  /// Runs the complete PDF → Gemini → Firestore pipeline.
  ///
  /// All parameters have sensible defaults from the constants above.
  /// Override them when calling from a button handler or test harness.
  static Future<void> run({
    String? geminiApiKey,
    String pdfAssetPath = _kPdfAssetPath,
    int startPage = _kStartPageIndex,
    int endPage = _kEndPageIndex,
  }) async {
    final Stopwatch stopwatch = Stopwatch()..start();

    try {
      // -- 1. Bootstrap -------------------------------------------------------
      _log('Initializing Flutter bindings & Firebase...');
      WidgetsFlutterBinding.ensureInitialized();
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );

      final String apiKey = geminiApiKey ?? _readGeminiApiKey();
      if (apiKey.trim().isEmpty) {
        throw Exception(
          'Missing Gemini API key. '
          'Pass geminiApiKey or compile with --dart-define=GEMINI_API_KEY=...',
        );
      }

      // -- 2. Load PDF --------------------------------------------------------
      _log('Loading PDF: $pdfAssetPath');
      final ByteData rawBytes = await rootBundle.load(pdfAssetPath);
      final Uint8List bytes = rawBytes.buffer.asUint8List();
      final PdfDocument document = PdfDocument(inputBytes: bytes);
      final PdfTextExtractor extractor = PdfTextExtractor(document);
      final int totalPages = document.pages.count;
      _log('PDF loaded — $totalPages pages.');

      // -- 3. Configure Gemini ------------------------------------------------
      final GenerativeModel model = _buildModel(apiKey);

      // -- 4. Chunk loop ------------------------------------------------------
      final int lastPage = endPage.clamp(0, totalPages - 1);
      int totalSchemes = 0;
      int chunksProcessed = 0;
      int chunksSkipped = 0;
      int chunksFailed = 0;

      for (int chunkStart = startPage;
          chunkStart <= lastPage;
          chunkStart += _kPagesPerChunk) {
        final int chunkEnd =
            (chunkStart + _kPagesPerChunk - 1).clamp(0, lastPage);
        final String label =
            'pages ${chunkStart + 1}–${chunkEnd + 1} of $totalPages';

        _log('─── Processing $label ───');

        try {
          // Extract text
          final String chunkText = extractor.extractText(
            startPageIndex: chunkStart,
            endPageIndex: chunkEnd,
          );

          if (chunkText.trim().isEmpty) {
            _log('  ↳ Empty text — skipping.');
            chunksSkipped++;
            continue;
          }

          // Build prompt & call Gemini
          final String prompt =
              _buildPrompt(chunkText, chunkStart, chunkEnd, totalPages);
          _log('  ↳ Sending to Gemini ($label)...');
          final GenerateContentResponse response =
              await model.generateContent([Content.text(prompt)]);
          final String responseText = response.text?.trim() ?? '';

          if (responseText.isEmpty) {
            _log('  ↳ Gemini returned empty response — skipping.');
            chunksSkipped++;
            continue;
          }

          // Parse JSON
          final List<Map<String, dynamic>> schemes =
              _parseSchemesFromResponse(responseText);
          _log('  ↳ Parsed ${schemes.length} scheme(s).');

          if (schemes.isEmpty) {
            chunksSkipped++;
            continue;
          }

          // Upload to Firestore
          await _uploadSchemes(schemes);
          totalSchemes += schemes.length;
          chunksProcessed++;
          _log('  ✔ Uploaded. Running total: $totalSchemes schemes.');
        } on FormatException catch (e) {
          // Bad JSON from Gemini — log & skip, don't crash the whole pipeline.
          _log('  ✗ JSON parse error on $label: $e');
          _log('  ↳ Skipping this chunk.');
          chunksFailed++;
          continue;
        } catch (error, stackTrace) {
          _log('  ✗ Failed on $label: $error');
          _log('$stackTrace');
          chunksFailed++;
          continue;
        } finally {
          _log(
            '  ⏳ Throttling ${_kDelayBetweenChunks.inSeconds}s '
            'before next chunk...',
          );
          await Future.delayed(_kDelayBetweenChunks);
        }
      }

      // -- 5. Cleanup ---------------------------------------------------------
      document.dispose();
      stopwatch.stop();

      _log('═══════════════════════════════════════════');
      _log('Pipeline complete in ${stopwatch.elapsed}.');
      _log('  Schemes uploaded : $totalSchemes');
      _log('  Chunks processed : $chunksProcessed');
      _log('  Chunks skipped   : $chunksSkipped');
      _log('  Chunks failed    : $chunksFailed');
      _log('═══════════════════════════════════════════');
    } catch (error, stackTrace) {
      stopwatch.stop();
      _log('✗ FATAL: $error');
      _log('$stackTrace');
      rethrow;
    }
  }

  // =========================================================================
  // GEMINI MODEL
  // =========================================================================

  /// Builds the [GenerativeModel] with strict JSON output enforcement.
  static GenerativeModel _buildModel(String apiKey) {
    return GenerativeModel(
      model: _kModelName,
      apiKey: apiKey,
      generationConfig: GenerationConfig(
        temperature: 0.1,
        maxOutputTokens: 8192,
        responseMimeType: 'application/json',
      ),
      systemInstruction: Content.system(
        'You are an elite data-mining agent building a deterministic matching '
        'engine for Indian Government Schemes. '
        'Scan the provided text. You MUST extract every main scheme AND every '
        'sub-scheme, mission, or component as a separate standalone JSON '
        'object. Never group sub-schemes together. '
        'Synthesize the text into strict integer/boolean eligibility rules '
        'required by the schema. '
        'If a scheme targets "marginalized sections" or "weaker sections," '
        'explicitly add "SC" and "ST" to castes_allowed. '
        'If a scheme is for "Below Poverty Line" families, add "BPL" to '
        'castes_allowed and set max_income_inr to 100000. '
        'Pay EXTREME attention to numbers: age limits, income ceilings, '
        'and percentage thresholds. '
        'Return ONLY valid JSON — a JSON array of objects. '
        'If the text is a Table of Contents, index, foreword, or contains '
        'no extractable schemes, return an empty JSON array []. '
        'Do NOT fabricate, hallucinate, or repeat schemes.',
      ),
    );
  }

  // =========================================================================
  // PROMPT
  // =========================================================================

  static String _buildPrompt(
    String chunkText,
    int startPage,
    int endPage,
    int totalPages,
  ) {
    return '''
You are an elite data-mining agent building a DETERMINISTIC MATCHING ENGINE.

Return ONLY a strictly valid JSON array. No markdown fences. No commentary.

EXTRACTION RULES (MANDATORY):
1. Extract EVERY main scheme AND every sub-scheme / mission component as a
   SEPARATE standalone JSON object.
2. If "Mission Shakti" lists sub-programs "Sambal" and "Samarthya," output
   THREE separate entries (the parent mission AND each sub-program).
3. NEVER group multiple programs into one object.
4. Be EXHAUSTIVE — do not skip any program, component, or numbered item.

EACH JSON OBJECT MUST match this exact schema:

{
  "id": "<slugified-name, e.g. pm-kisan-samman-nidhi>",
  "name": "<Full official name>",
  "section": "Central",
  "ministry": "<Full ministry name, e.g. Ministry of Health & Family Welfare>",
  "description": "<Concise 2-sentence summary of purpose & benefits>",
  "search_tags": ["<10-15 semantic NLP keywords for search matching>"],
  "eligibility": {
    "min_age": <int, default 0>,
    "max_age": <int, default 100>,
    "max_income_inr": <int, default 99999999>,
    "gender": "<male | female | transgender | all>",
    "castes_allowed": ["<e.g. General, SC, ST, OBC, EWS, BPL>"],
    "occupations": ["<e.g. farmer, student, msme, unemployed, labourer>"],
    "is_rural_only": <bool>,
    "is_urban_only": <bool>
  }
}

ELIGIBILITY INFERENCE RULES:
- If NO age limit is mentioned → min_age: 0, max_age: 100.
- If NO income limit is mentioned → max_income_inr: 99999999.
- If "marginalized sections" or "weaker sections" → castes_allowed must
  include "SC", "ST", "OBC".
- If "Below Poverty Line" → add "BPL" to castes_allowed,
  set max_income_inr to 100000.
- If caste/category is unrestricted → ["General", "SC", "ST", "OBC", "EWS"].
- If occupation is unspecified → ["all"].
- gender must be exactly one of: "male", "female", "transgender", "all".
- is_rural_only and is_urban_only default to false unless stated.
- search_tags MUST include 10-15 terms: synonyms, Hindi transliterations,
  and related concepts (e.g. for maternity: ["pregnancy", "maternity",
  "prenatal", "postnatal", "hospital", "delivery", "child", "mother",
  "health", "nutrition", "janani", "suraksha"]).

If the text contains NO government schemes (e.g. ToC, index, glossary),
return an empty JSON array: []
Do NOT fabricate or hallucinate schemes.

Chunk context: pages ${startPage + 1}–${endPage + 1} of $totalPages.

── SOURCE TEXT ──
$chunkText
''';
  }

  // =========================================================================
  // RESPONSE PARSING
  // =========================================================================

  /// Parses Gemini's JSON response into a list of scheme maps.
  ///
  /// Throws [FormatException] if the JSON is not a valid array — the caller
  /// catches this and skips the chunk gracefully.
  static List<Map<String, dynamic>> _parseSchemesFromResponse(
    String responseText,
  ) {
    final String cleaned = _stripMarkdownFences(responseText);

    late final dynamic decoded;
    try {
      decoded = jsonDecode(cleaned);
    } on FormatException catch (e) {
      throw FormatException(
        'Gemini returned invalid JSON: $e\n'
        'Raw (first 500 chars): ${cleaned.substring(0, cleaned.length.clamp(0, 500))}',
      );
    }

    if (decoded is! List) {
      throw const FormatException(
        'Gemini response is not a JSON array.',
      );
    }

    final List<Map<String, dynamic>> results = <Map<String, dynamic>>[];
    for (final dynamic item in decoded) {
      if (item is! Map) continue;

      final Map<String, dynamic> scheme = Map<String, dynamic>.from(item);

      // Ensure `id` exists as a clean slug.
      final String name = (scheme['name'] ?? '').toString().trim();
      if (name.isEmpty) continue; // Skip unnamed entries.

      scheme['id'] = _slugify(name);

      // Guarantee `section` is always "Central" for this PDF.
      scheme['section'] = 'Central';

      // Ensure eligibility sub-object exists with defaults.
      scheme['eligibility'] = _normalizeEligibility(
        scheme['eligibility'],
      );

      // Ensure search_tags is a list of strings.
      scheme['search_tags'] = _ensureStringList(scheme['search_tags']);

      results.add(scheme);
    }

    return results;
  }

  /// Normalises the eligibility map, filling in defaults for missing fields.
  static Map<String, dynamic> _normalizeEligibility(dynamic raw) {
    final Map<String, dynamic> e = raw is Map
        ? Map<String, dynamic>.from(raw)
        : <String, dynamic>{};

    return <String, dynamic>{
      'min_age': _toInt(e['min_age'], fallback: 0),
      'max_age': _toInt(e['max_age'], fallback: 100),
      'max_income_inr': _toInt(e['max_income_inr'], fallback: 99999999),
      'gender': _validGender(e['gender']),
      'castes_allowed': _ensureStringList(e['castes_allowed'],
          fallback: const <String>['General', 'SC', 'ST', 'OBC', 'EWS']),
      'occupations': _ensureStringList(e['occupations'],
          fallback: const <String>['all']),
      'is_rural_only': e['is_rural_only'] == true,
      'is_urban_only': e['is_urban_only'] == true,
    };
  }

  static String _stripMarkdownFences(String text) {
    final String trimmed = text.trim();
    if (trimmed.startsWith('```')) {
      final int firstNewline = trimmed.indexOf('\n');
      final int lastFence = trimmed.lastIndexOf('```');
      if (firstNewline != -1 && lastFence > firstNewline) {
        return trimmed.substring(firstNewline + 1, lastFence).trim();
      }
    }
    return trimmed;
  }

  // =========================================================================
  // FIRESTORE UPLOAD — BATCH WRITES WITH MERGE
  // =========================================================================

  /// Uploads schemes to Firestore using batched writes.
  ///
  /// Uses `.doc(id).set(data, SetOptions(merge: true))` so that:
  /// - Re-runs enrich existing docs without duplicating.
  /// - Arrays like `search_tags` are **overwritten cleanly** (merge replaces
  ///   top-level fields; nested maps are merged recursively).
  static Future<void> _uploadSchemes(
    List<Map<String, dynamic>> schemes,
  ) async {
    if (schemes.isEmpty) return;

    final FirebaseFirestore firestore = FirebaseFirestore.instance;
    WriteBatch batch = firestore.batch();
    int opsInBatch = 0;
    int totalUploaded = 0;

    Future<void> commitBatch() async {
      if (opsInBatch == 0) return;
      _log('  ↳ Committing batch ($opsInBatch ops)...');
      await batch.commit();
      totalUploaded += opsInBatch;
      batch = firestore.batch();
      opsInBatch = 0;
    }

    try {
      for (final Map<String, dynamic> scheme in schemes) {
        if (opsInBatch >= _kFirestoreBatchLimit) {
          await commitBatch();
        }

        final String docId = (scheme['id'] as String?) ?? 'scheme-unknown';

        batch.set(
          firestore.collection('schemes').doc(docId),
          scheme,
          SetOptions(merge: true),
        );
        opsInBatch++;
      }

      await commitBatch();
      _log('  ↳ Total committed: $totalUploaded scheme(s).');
    } catch (error, stackTrace) {
      _log('Firestore upload failed: $error');
      _log('$stackTrace');
      rethrow;
    }
  }

  // =========================================================================
  // HELPERS
  // =========================================================================

  static String _readGeminiApiKey() {
    return const String.fromEnvironment('GEMINI_API_KEY');
  }

  /// Turns a scheme name into a Firestore-safe document ID.
  /// "PM Kisan Samman Nidhi" → "pm-kisan-samman-nidhi"
  static String _slugify(String text) {
    if (text.trim().isEmpty) return 'scheme-unknown';
    return text
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
  }

  static int _toInt(dynamic value, {required int fallback}) {
    if (value is int) return value;
    if (value is num) return value.round();
    if (value is String) {
      final int? parsed = int.tryParse(value.replaceAll(',', ''));
      if (parsed != null) return parsed;
    }
    return fallback;
  }

  static String _validGender(dynamic value) {
    final String g = (value ?? 'all').toString().toLowerCase().trim();
    const Set<String> allowed = <String>{
      'male',
      'female',
      'transgender',
      'all',
    };
    return allowed.contains(g) ? g : 'all';
  }

  static List<String> _ensureStringList(
    dynamic value, {
    List<String> fallback = const <String>[],
  }) {
    if (value is List) {
      return value
          .whereType<Object>()
          .map((Object e) => e.toString().trim())
          .where((String s) => s.isNotEmpty)
          .toList(growable: false);
    }
    if (value is String && value.trim().isNotEmpty) {
      return value
          .split(',')
          .map((String s) => s.trim())
          .where((String s) => s.isNotEmpty)
          .toList(growable: false);
    }
    return List<String>.from(fallback);
  }

  static void _log(String message) {
    // ignore: avoid_print
    print('[pipeline] $message');
  }
}