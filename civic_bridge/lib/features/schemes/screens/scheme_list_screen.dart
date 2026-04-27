import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/models/scheme.dart';
import '../../../core/services/scheme_api_service.dart';
import '../../../core/theme/app_theme.dart';

class SchemeListScreen extends StatefulWidget {
  const SchemeListScreen({super.key, required this.category});

  final String category;

  @override
  State<SchemeListScreen> createState() => _SchemeListScreenState();
}

class _SchemeListScreenState extends State<SchemeListScreen> {
  static const String _cacheKey = 'cached_schemes';

  final SchemeApiService _schemeApiService = SchemeApiService();

  bool _isLoading = true;
  bool _isRefreshing = false;
  List<Map<String, dynamic>> _schemes = <Map<String, dynamic>>[];

  @override
  void initState() {
    super.initState();
    unawaited(_loadCachedThenRefresh());
  }

  Future<void> _loadCachedThenRefresh() async {
    await _loadCachedSchemes();
    await _refreshSchemesFromNetwork();
  }

  Future<void> _loadCachedSchemes() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? cachedSchemes = prefs.getString(_cacheKey);

    if (cachedSchemes == null || cachedSchemes.trim().isEmpty) {
      return;
    }

    try {
      final dynamic decoded = jsonDecode(cachedSchemes);
      if (decoded is! List) {
        return;
      }

      final List<Map<String, dynamic>> cachedList = decoded
          .whereType<Map>()
          .map((dynamic item) => Map<String, dynamic>.from(item))
          .map(_normalizeScheme)
          .toList();

      if (!mounted) {
        return;
      }

      setState(() {
        _schemes = cachedList;
        _isLoading = false;
      });
    } catch (_) {
      // Ignore invalid cache and fall through to network refresh.
    }
  }

  Future<void> _refreshSchemesFromNetwork() async {
    if (!mounted) {
      return;
    }

    setState(() {
      _isRefreshing = true;
    });

    try {
      final List<Map<String, dynamic>> freshSchemes = await _fetchSchemes();
      if (!mounted) {
        return;
      }

      setState(() {
        _schemes = freshSchemes;
        _isLoading = false;
      });

      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cacheKey, jsonEncode(freshSchemes));
    } catch (_) {
      if (!mounted) {
        return;
      }

      setState(() {
        _isLoading = false;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isRefreshing = false;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>> _fetchSchemes() async {
    final List<Map<String, dynamic>> schemes = await _schemeApiService
        .fetchSchemes(<String, dynamic>{});

    return schemes.map(_normalizeScheme).toList();
  }

  Map<String, dynamic> _normalizeScheme(Map<String, dynamic> scheme) {
    final Map<String, dynamic> normalized = Map<String, dynamic>.from(scheme);
    final String existingId = normalized['id']?.toString().trim() ?? '';

    if (existingId.isEmpty) {
      normalized['id'] = _buildSchemeId(normalized);
    }

    return normalized;
  }

  String _buildSchemeId(Map<String, dynamic> scheme) {
    final List<String> parts = <String>[
      scheme['name']?.toString().trim() ?? '',
      scheme['category']?.toString().trim() ?? '',
      scheme['benefit']?.toString().trim() ?? '',
      scheme['deadline']?.toString().trim() ?? '',
    ].where((String value) => value.isNotEmpty).toList();

    if (parts.isEmpty) {
      return 'scheme_unknown';
    }

    return 'scheme_${base64Url.encode(utf8.encode(parts.join('|').toLowerCase())).replaceAll('=', '')}';
  }

  String _normalizeCategory(String value) {
    return value.trim().toLowerCase();
  }

  List<Map<String, dynamic>> _filteredSchemes() {
    final String selectedCategory = _normalizeCategory(widget.category);
    final List<Map<String, dynamic>> filtered = _schemes.where((scheme) {
      if (selectedCategory.isEmpty || selectedCategory == 'general') {
        return true;
      }

      final String schemeCategory = _normalizeCategory(
        scheme['category']?.toString() ?? '',
      );
      return schemeCategory == selectedCategory;
    }).toList();

    filtered.sort((Map<String, dynamic> left, Map<String, dynamic> right) {
      return (left['name']?.toString() ?? '').compareTo(
        right['name']?.toString() ?? '',
      );
    });

    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final String normalizedCategory =
        _normalizeCategory(widget.category).isEmpty
        ? 'general'
        : _normalizeCategory(widget.category);
    final List<Map<String, dynamic>> schemes = _filteredSchemes();

    return Scaffold(
      backgroundColor: AppTheme.backgroundBlue,
      appBar: AppBar(
        title: const Text('Schemes'),
        backgroundColor: Colors.transparent,
        foregroundColor: AppTheme.primaryText,
        elevation: 0,
        actions: [
          if (_isRefreshing)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      AppTheme.primaryBlue,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refreshSchemesFromNetwork,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              sliver: SliverToBoxAdapter(
                child: _HeaderCard(
                  category: normalizedCategory,
                  count: schemes.length,
                  isRefreshing: _isRefreshing,
                ),
              ),
            ),
            if (_isLoading && schemes.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primaryBlue),
                ),
              )
            else if (schemes.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: _EmptySchemeState(category: normalizedCategory),
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                sliver: SliverList.separated(
                  itemCount: schemes.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 14),
                  itemBuilder: (context, index) {
                    final Map<String, dynamic> scheme = schemes[index];
                    return _SchemeCard(scheme: scheme);
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  const _HeaderCard({
    required this.category,
    required this.count,
    required this.isRefreshing,
  });

  final String category;
  final int count;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.08),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.softAccent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  category.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
              const Spacer(),
              if (isRefreshing)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.primaryBlue,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          const Text(
            'Filtered scheme results',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: AppTheme.primaryText,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Cached data appears instantly, then fresh results refresh in the background.',
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppTheme.secondaryText,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              _StatPill(label: 'Results', value: '$count'),
              const SizedBox(width: 10),
              const _StatPill(label: 'Cache', value: 'Live'),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  const _StatPill({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.backgroundBlue,
        borderRadius: BorderRadius.circular(999),
      ),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
            fontSize: 13,
            color: AppTheme.secondaryText,
            fontWeight: FontWeight.w600,
          ),
          children: [
            TextSpan(
              text: '$value ',
              style: const TextStyle(
                color: AppTheme.primaryText,
                fontWeight: FontWeight.w800,
              ),
            ),
            TextSpan(text: label),
          ],
        ),
      ),
    );
  }
}

class _SchemeCard extends StatelessWidget {
  const _SchemeCard({required this.scheme});

  final Map<String, dynamic> scheme;

  @override
  Widget build(BuildContext context) {
    final Scheme schemeData = Scheme.fromMap(scheme);
    final String title = (scheme['name'] as String?)?.trim().isNotEmpty == true
        ? scheme['name'].toString()
        : 'Scheme';
    final String description =
        (scheme['description'] as String?)?.trim().isNotEmpty == true
        ? scheme['description'].toString()
        : 'No description available.';
    final String category =
        (scheme['category'] as String?)?.trim().isNotEmpty == true
        ? scheme['category'].toString()
        : 'General';
    final String benefit =
        (scheme['benefit'] as String?)?.trim().isNotEmpty == true
        ? scheme['benefit'].toString()
        : 'Benefit not listed';

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.08),
            blurRadius: 24,
            spreadRadius: 0,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.primaryText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.softAccent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  category,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.primaryBlue,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: AppTheme.secondaryText,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            benefit,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.primaryText,
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () async {
                final Uri url = Uri.parse(schemeData.portalUrl);
                if (!await launchUrl(
                  url,
                  mode: LaunchMode.externalApplication,
                )) {
                  throw Exception('Could not launch $url');
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryBlue,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              child: const Text('Visit Official Portal'),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySchemeState extends StatelessWidget {
  const _EmptySchemeState({required this.category});

  final String category;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.surfaceWhite,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.blue.withOpacity(0.08),
              blurRadius: 24,
              spreadRadius: 0,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.inbox_outlined,
              size: 42,
              color: AppTheme.primaryBlue,
            ),
            const SizedBox(height: 10),
            const Text(
              'No schemes available',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: AppTheme.primaryText,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Try a different category than "$category" or check back when the network refresh completes.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.45,
                color: AppTheme.secondaryText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
