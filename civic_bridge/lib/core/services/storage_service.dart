import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class StorageService {
  static const String _profileKey = 'saved_profile';
  static const String _vaultDocumentPrefix = 'vault_';
  static const String _savedSchemesKey = 'saved_scheme_ids';
  static const String _seenNewsUpdateIdsKey = 'seen_news_update_ids';

  Future<void> saveProfile(Map<String, dynamic> profile) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, json.encode(profile));
  }

  Future<Map<String, dynamic>?> getProfile() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? profileString = prefs.getString(_profileKey);

    if (profileString == null || profileString.isEmpty) {
      return null;
    }

    final dynamic decoded = json.decode(profileString);
    if (decoded is Map<String, dynamic>) {
      return decoded;
    }

    if (decoded is Map) {
      return Map<String, dynamic>.from(decoded);
    }

    return null;
  }

  Future<List<Map<String, dynamic>>> getUploadedDocuments() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<Map<String, dynamic>> uploadedDocuments =
        <Map<String, dynamic>>[];

    for (final String key in prefs.getKeys()) {
      if (!key.startsWith(_vaultDocumentPrefix)) {
        continue;
      }

      final String? documentString = prefs.getString(key);
      if (documentString == null || documentString.isEmpty) {
        continue;
      }

      try {
        final dynamic decoded = json.decode(documentString);
        if (decoded is Map<String, dynamic>) {
          if (decoded['isUploaded'] == true) {
            uploadedDocuments.add(decoded);
          }
          continue;
        }

        if (decoded is Map) {
          final Map<String, dynamic> document = Map<String, dynamic>.from(
            decoded,
          );
          if (document['isUploaded'] == true) {
            uploadedDocuments.add(document);
          }
        }
      } catch (_) {
        continue;
      }
    }

    return uploadedDocuments;
  }

  Future<List<Map<String, dynamic>>> getUploadedDocs() async {
    return getUploadedDocuments();
  }

  Future<List<String>> getSavedSchemeIds() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> savedIds =
        prefs.getStringList(_savedSchemesKey) ?? <String>[];

    return savedIds
        .map((String id) => id.trim())
        .where((String id) => id.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<void> saveSavedSchemeIds(List<String> schemeIds) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_savedSchemesKey, schemeIds);
  }

  Future<List<String>> getSeenNewsUpdateIds() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> seenIds =
        prefs.getStringList(_seenNewsUpdateIdsKey) ?? <String>[];

    return seenIds
        .map((String id) => id.trim())
        .where((String id) => id.isNotEmpty)
        .toSet()
        .toList();
  }

  Future<void> saveSeenNewsUpdateIds(List<String> updateIds) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_seenNewsUpdateIdsKey, updateIds);
  }
}
