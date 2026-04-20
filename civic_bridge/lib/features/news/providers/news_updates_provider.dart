import 'package:flutter/material.dart';

import '../../../core/services/news_updates_service.dart';
import '../../../core/services/storage_service.dart';

class NewsUpdatesProvider extends ChangeNotifier {
  NewsUpdatesProvider({
    NewsUpdatesService? newsUpdatesService,
    StorageService? storageService,
  }) : _newsUpdatesService = newsUpdatesService ?? NewsUpdatesService.instance,
       _storageService = storageService ?? StorageService();

  final NewsUpdatesService _newsUpdatesService;
  final StorageService _storageService;

  final List<NewsUpdate> _updates = <NewsUpdate>[];
  final Set<String> _seenUpdateIds = <String>{};
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  List<NewsUpdate> get updates => List<NewsUpdate>.unmodifiable(_updates);

  int get unreadCount {
    return _updates
        .where((NewsUpdate update) => !_seenUpdateIds.contains(update.id))
        .length;
  }

  bool get hasUnreadUpdates => unreadCount > 0;

  bool isUnread(String updateId) => !_seenUpdateIds.contains(updateId.trim());

  Future<void> initialize() async {
    final List<NewsUpdate> loadedUpdates = await _newsUpdatesService
        .fetchLatestUpdates();
    final List<String> seenIds = await _storageService.getSeenNewsUpdateIds();

    _updates
      ..clear()
      ..addAll(loadedUpdates);
    _seenUpdateIds
      ..clear()
      ..addAll(seenIds.where((String id) => id.trim().isNotEmpty));
    _isLoaded = true;
    notifyListeners();
  }

  Future<void> markAsRead(String updateId) async {
    final String normalizedId = updateId.trim();
    if (normalizedId.isEmpty || !_seenUpdateIds.add(normalizedId)) {
      return;
    }

    await _persist();
  }

  Future<void> markAllAsRead() async {
    if (_updates.isEmpty) {
      return;
    }

    _seenUpdateIds.addAll(_updates.map((NewsUpdate update) => update.id));
    await _persist();
  }

  Future<void> refresh() async {
    await initialize();
  }

  Future<void> _persist() async {
    await _storageService.saveSeenNewsUpdateIds(
      _seenUpdateIds.toList(growable: false),
    );
    notifyListeners();
  }
}
