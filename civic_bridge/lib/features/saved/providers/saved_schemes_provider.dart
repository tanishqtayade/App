import 'package:flutter/material.dart';

import '../../../core/services/storage_service.dart';

class SavedSchemesProvider extends ChangeNotifier {
  SavedSchemesProvider({StorageService? storageService})
    : _storageService = storageService ?? StorageService();

  final StorageService _storageService;
  final Set<String> _savedSchemeIds = <String>{};
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  List<String> get savedSchemeIds => _savedSchemeIds.toList(growable: false);

  bool isSaved(String schemeId) {
    return _savedSchemeIds.contains(schemeId.trim());
  }

  Future<void> initialize() async {
    final List<String> storedIds = await _storageService.getSavedSchemeIds();
    _savedSchemeIds
      ..clear()
      ..addAll(storedIds.where((String id) => id.trim().isNotEmpty));
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> toggleScheme(String schemeId) async {
    final String normalizedId = schemeId.trim();
    if (normalizedId.isEmpty) {
      return;
    }

    if (_savedSchemeIds.contains(normalizedId)) {
      _savedSchemeIds.remove(normalizedId);
    } else {
      _savedSchemeIds.add(normalizedId);
    }

    await _persist();
  }

  Future<void> saveScheme(String schemeId) async {
    final String normalizedId = schemeId.trim();
    if (normalizedId.isEmpty || _savedSchemeIds.contains(normalizedId)) {
      return;
    }

    _savedSchemeIds.add(normalizedId);
    await _persist();
  }

  Future<void> removeScheme(String schemeId) async {
    final String normalizedId = schemeId.trim();
    if (!_savedSchemeIds.remove(normalizedId)) {
      return;
    }

    await _persist();
  }

  Future<void> _persist() async {
    await _storageService.saveSavedSchemeIds(savedSchemeIds);
    notifyListeners();
  }
}
