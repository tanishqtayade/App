import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

class FirebaseMigration {
  static final List<Map<String, dynamic>> _seedSchemes = <Map<String, dynamic>>[
    <String, dynamic>{
      'name': 'Ayushman Bharat (PM-JAY)',
      'description': 'Health cover for eligible families.',
      'category': 'Health',
      'benefit': 'Health insurance support',
      'portalUrl': 'https://pmjay.gov.in/',
      'rules': <String, dynamic>{
        'minAge': 18,
        'maxAge': 99,
        'maxIncome': 500000.0,
        'requiredState': 'All',
        'targetGender': 'All',
        'requiredCategory': 'All',
        'requiredOccupation': 'All',
      },
    },
    <String, dynamic>{
      'name': 'PM-KISAN',
      'description': 'Income support for eligible farmers.',
      'category': 'Agriculture',
      'benefit': 'Direct financial support',
      'portalUrl': 'https://pmkisan.gov.in/',
      'rules': <String, dynamic>{
        'minAge': 18,
        'maxAge': 99,
        'maxIncome': 2000000.0,
        'requiredState': 'All',
        'targetGender': 'All',
        'requiredCategory': 'All',
        'requiredOccupation': 'Farmer',
      },
    },
  ];

  static Future<void> uploadAllSchemes(BuildContext context) async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Migration Started')),
    );

    try {
      for (final Map<String, dynamic> scheme in _seedSchemes) {
        await FirebaseFirestore.instance.collection('schemes').add(scheme);
      }

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Migration Success')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Migration Failed')),
        );
      }
    }
  }
}