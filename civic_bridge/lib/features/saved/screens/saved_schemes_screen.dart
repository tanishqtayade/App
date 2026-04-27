import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/scheme.dart';
import '../../../core/services/scheme_api_service.dart';
import '../../../core/services/scheme_match_service.dart';
import '../../../core/services/storage_service.dart';
import '../../home/widgets/scheme_detail_sheet.dart';
import '../providers/saved_schemes_provider.dart';

Scheme _resolveGovernmentScheme(Map<String, dynamic> scheme) {
  final String schemeName =
      (scheme['name'] as String?)?.trim().toLowerCase() ?? '';
  final String schemeCategory =
      (scheme['category'] as String?)?.trim().toLowerCase() ?? '';

  for (final Scheme candidate in governmentSchemes) {
    final String candidateName = candidate.name.trim().toLowerCase();
    final String candidateCategory = candidate.category.trim().toLowerCase();

    if (candidateName == schemeName || candidateCategory == schemeCategory) {
      return candidate;
    }
  }

  return governmentSchemes.first;
}

class SavedSchemesScreen extends StatefulWidget {
  const SavedSchemesScreen({super.key});

  @override
  State<SavedSchemesScreen> createState() => _SavedSchemesScreenState();
}

class _SavedSchemesScreenState extends State<SavedSchemesScreen> {
  static const Color _primaryColor = Color(0xFF156B3B);

  late final Future<_SavedSchemesData> _savedSchemesDataFuture;

  @override
  void initState() {
    super.initState();
    _savedSchemesDataFuture = _loadSavedSchemesData();
  }

  Future<_SavedSchemesData> _loadSavedSchemesData() async {
    final Map<String, dynamic>? profile = await StorageService().getProfile();
    final List<Map<String, dynamic>> schemes = await SchemeApiService()
        .fetchSchemes(<String, dynamic>{});

    return _SavedSchemesData(profile: profile, schemes: schemes);
  }

  @override
  Widget build(BuildContext context) {
    final SavedSchemesProvider savedSchemesProvider = context
        .watch<SavedSchemesProvider>();

    return Scaffold(
      backgroundColor: const Color(0xFFF0F9FF),
      appBar: AppBar(
        title: const Text('Saved Schemes'),
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: FutureBuilder<_SavedSchemesData>(
        future: _savedSchemesDataFuture,
        builder: (context, snapshot) {
          if (!savedSchemesProvider.isLoaded ||
              snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: _primaryColor),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return _buildEmptyState(
              message: 'Unable to load saved schemes right now.',
            );
          }

          final Set<String> savedIds = savedSchemesProvider.savedSchemeIds
              .toSet();
          final _SavedSchemesData data = snapshot.data!;
          final List<Map<String, dynamic>> savedSchemes = data.schemes.where((
            Map<String, dynamic> scheme,
          ) {
            final String schemeId = (scheme['id'] as String?) ?? '';
            return savedIds.contains(schemeId);
          }).toList();

          if (savedSchemes.isEmpty) {
            return _buildEmptyState(
              message:
                  'No schemes saved yet. Explore the home page to find some!',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: savedSchemes.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (context, index) {
              final Map<String, dynamic> scheme = savedSchemes[index];
              final SchemeMatchResult matchResult = compareProfileToScheme(
                profile: data.profile,
                scheme: scheme,
              );
              final String name = (scheme['name'] as String?) ?? 'Scheme';
              final String description =
                  (scheme['description'] as String?) ??
                  'No description available.';
              final String category =
                  (scheme['category'] as String?) ?? 'General';
              final String? deadline = scheme['deadline'] as String?;

              return _SavedSchemeCard(
                matchResult: matchResult,
                name: name,
                description: description,
                category: category,
                deadline: deadline,
                onTap: () async {
                  final Scheme realScheme = _resolveGovernmentScheme(scheme);
                  await showSchemeDetailSheet(
                    context,
                    scheme: realScheme.toMap(),
                    matchResult: matchResult,
                  );
                },
                onWhyPressed: matchResult.isLowMatch
                    ? () {
                        showSchemeMatchWhySheet(
                          context,
                          schemeName: name,
                          result: matchResult,
                        );
                      }
                    : null,
                onBookmarkToggle: () {
                  savedSchemesProvider.removeScheme(
                    (scheme['id'] as String?) ?? '',
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState({required String message}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 92,
              width: 92,
              decoration: BoxDecoration(
                color: const Color(0xFFF0F7F2),
                borderRadius: BorderRadius.circular(28),
              ),
              child: const Icon(
                Icons.bookmark_outline_rounded,
                size: 46,
                color: _primaryColor,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 16,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: Color(0xFF475569),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedSchemeCard extends StatelessWidget {
  const _SavedSchemeCard({
    required this.matchResult,
    required this.name,
    required this.description,
    required this.category,
    required this.deadline,
    required this.onTap,
    required this.onWhyPressed,
    required this.onBookmarkToggle,
  });

  final SchemeMatchResult matchResult;
  final String name;
  final String description;
  final String category;
  final String? deadline;
  final Future<void> Function() onTap;
  final VoidCallback? onWhyPressed;
  final VoidCallback onBookmarkToggle;

  @override
  Widget build(BuildContext context) {
    final bool hasDeadline = deadline != null && deadline!.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          onTap();
        },
        borderRadius: BorderRadius.circular(22),
        child: Card(
          elevation: 0,
          color: Colors.white,
          shadowColor: Colors.black.withOpacity(0.04),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 48,
                      width: 48,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF0F7F2),
                        borderRadius: BorderRadius.all(Radius.circular(16)),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Color(0xFF156B3B),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onBookmarkToggle,
                      tooltip: 'Remove saved scheme',
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xFFDCFCE7),
                        foregroundColor: const Color(0xFF15803D),
                        shape: const CircleBorder(),
                      ),
                      icon: const Icon(Icons.bookmark_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SchemeMatchSummary(
                    result: matchResult,
                    onWhyPressed: onWhyPressed,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          hasDeadline
                              ? 'Deadline: $deadline'
                              : 'Deadline not listed',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: hasDeadline
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFF64748B),
                          ),
                        ),
                      ),
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: onBookmarkToggle,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                      label: const Text('Unsave'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFB91C1C),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SavedSchemesData {
  const _SavedSchemesData({required this.profile, required this.schemes});

  final Map<String, dynamic>? profile;
  final List<Map<String, dynamic>> schemes;
}
