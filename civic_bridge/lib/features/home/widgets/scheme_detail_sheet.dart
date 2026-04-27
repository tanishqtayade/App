import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/scheme_match_service.dart';

Future<void> showSchemeDetailSheet(
  BuildContext context, {
  required Map<String, dynamic> scheme,
  SchemeMatchResult? matchResult,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (BuildContext sheetContext) {
      return _SchemeDetailSheet(
        scheme: scheme,
        matchResult: matchResult,
      );
    },
  );
}

class _SchemeDetailSheet extends StatelessWidget {
  const _SchemeDetailSheet({
    required this.scheme,
    required this.matchResult,
  });

  final Map<String, dynamic> scheme;
  final SchemeMatchResult? matchResult;

  @override
  Widget build(BuildContext context) {
    final String name = (scheme['name'] as String?) ?? 'Scheme';
    final String category = (scheme['category'] as String?) ?? 'General';
    final String description =
        (scheme['description'] as String?) ?? 'No description available.';
    final String offersText = _firstNonEmptyString(scheme, <String>[
          'description',
          'benefit',
        ]) ??
        'Details not available at this time.';
    final String? deadline = scheme['deadline'] as String?;
    final String? officialUrl = _resolveApplicationUrl(scheme);
    final bool hasDeadline = deadline != null && deadline.trim().isNotEmpty;

    return SafeArea(
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.88,
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 44,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 56,
                          width: 56,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF0F7F2),
                            borderRadius: BorderRadius.all(Radius.circular(18)),
                          ),
                          child: const Icon(
                            Icons.verified_rounded,
                            color: Color(0xFF156B3B),
                            size: 30,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                category,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (matchResult != null) ...[
                      SchemeMatchSummary(result: matchResult!),
                      const SizedBox(height: 18),
                    ],
                    _SectionCard(
                      title: 'About this scheme',
                      child: Text(
                        description,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'What it offers',
                      child: Text(
                        offersText,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: Color(0xFF334155),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Application details',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _DetailRow(
                            label: 'Deadline',
                            value: hasDeadline ? deadline : 'Deadline not listed',
                          ),
                          const SizedBox(height: 10),
                          _DetailRow(
                            label: 'Official portal',
                            value: officialUrl ?? 'Not available',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const _DisclaimerCard(),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () async {
                    try {
                      final String url =
                          _firstNonEmptyString(scheme, <String>[
                                'officialUrl',
                                'applicationUrl',
                                'applyUrl',
                                'websiteUrl',
                                'portalUrl',
                              ]) ??
                          'https://www.myscheme.gov.in/';
                      final Uri? uri = Uri.tryParse(url);

                      if (uri == null) {
                        throw FormatException('Invalid URL');
                      }

                      final bool launched = await launchUrl(
                        uri,
                        mode: LaunchMode.externalApplication,
                      );

                      if (!launched) {
                        throw Exception('Launch failed');
                      }
                    } catch (_) {
                      if (!context.mounted) {
                        return;
                      }

                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not open the website.'),
                        ),
                      );
                    }
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF156B3B),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    textStyle: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.open_in_new_rounded),
                  label: const Text('Apply Now'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _resolveApplicationUrl(Map<String, dynamic> scheme) {
    final String? directUrl = _firstNonEmptyString(scheme, <String>[
      'officialUrl',
      'applicationUrl',
      'applyUrl',
      'websiteUrl',
      'portalUrl',
    ]);

    if (directUrl != null) {
      return directUrl;
    }

    final String name = (scheme['name'] as String?)?.trim().toLowerCase() ?? '';
    if (name.contains('pm kisan')) {
      return 'https://pmkisan.gov.in/';
    }
    if (name.contains('ayushman bharat')) {
      return 'https://beneficiary.nha.gov.in/';
    }
    if (name.contains('pmay') || name.contains('pradhan mantri awas')) {
      return 'https://pmaymis.gov.in/';
    }

    return null;
  }

  String? _firstNonEmptyString(
    Map<String, dynamic> source,
    List<String> keys,
  ) {
    for (final String key in keys) {
      final String value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) {
        return value;
      }
    }

    return null;
  }

}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Color(0xFF64748B),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF334155),
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _DisclaimerCard extends StatelessWidget {
  const _DisclaimerCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEFCE8),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline_rounded, color: Color(0xFFB45309), size: 20),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'You are now being redirected to the official government portal.',
              style: TextStyle(
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w600,
                color: Color(0xFF92400E),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
