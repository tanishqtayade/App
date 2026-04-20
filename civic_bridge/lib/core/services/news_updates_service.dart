import 'package:flutter/material.dart';

class NewsUpdate {
  const NewsUpdate({
    required this.id,
    required this.title,
    required this.summary,
    required this.category,
    required this.publishedLabel,
    required this.icon,
    required this.accentColor,
    required this.sourceUrl,
  });

  final String id;
  final String title;
  final String summary;
  final String category;
  final String publishedLabel;
  final IconData icon;
  final Color accentColor;
  final String? sourceUrl;
}

class NewsUpdatesService {
  NewsUpdatesService._internal();

  static final NewsUpdatesService instance = NewsUpdatesService._internal();

  Future<List<NewsUpdate>> fetchLatestUpdates() async {
    await Future<void>.delayed(const Duration(milliseconds: 350));

    return const <NewsUpdate>[
      NewsUpdate(
        id: 'pm_kisan_deadline_oct_30',
        title: '📅 New Deadline for PM-Kisan: Oct 30',
        summary:
            'Eligible farmers now have extra time to complete registration before the new deadline.',
        category: 'Deadline',
        publishedLabel: 'Today',
        icon: Icons.event_rounded,
        accentColor: Color(0xFFB45309),
        sourceUrl: 'https://pmkisan.gov.in/',
      ),
      NewsUpdate(
        id: 'up_girls_scholarship_launch',
        title: '🗞️ UP Government launches new scholarship for girls.',
        summary:
            'The latest scholarship aims to help more girls continue school and college with financial support.',
        category: 'Scholarship',
        publishedLabel: 'Just now',
        icon: Icons.school_rounded,
        accentColor: Color(0xFF2563EB),
        sourceUrl: 'https://scholarship.up.gov.in/',
      ),
      NewsUpdate(
        id: 'ayushman_camp_update',
        title: '🏥 Ayushman Bharat camp dates announced for rural districts.',
        summary:
            'New help camps are rolling out this week to support families with verification and enrollment.',
        category: 'Health',
        publishedLabel: '3 hours ago',
        icon: Icons.local_hospital_rounded,
        accentColor: Color(0xFF15803D),
        sourceUrl: 'https://beneficiary.nha.gov.in/',
      ),
      NewsUpdate(
        id: 'pmay_extension_alert',
        title: '🏠 PMAY application support extended in select districts.',
        summary:
            'Housing assistance desks will stay open longer in selected areas to help more applicants complete forms.',
        category: 'Housing',
        publishedLabel: 'Yesterday',
        icon: Icons.house_rounded,
        accentColor: Color(0xFF7C3AED),
        sourceUrl: 'https://pmaymis.gov.in/',
      ),
    ];
  }
}
