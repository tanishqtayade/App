import 'dart:convert';

import 'package:http/http.dart' as http;

class SchemeApiService {
  SchemeApiService._internal();

  static final SchemeApiService _instance = SchemeApiService._internal();

  factory SchemeApiService() => _instance;

  final String baseUrl = 'https://mocki.io/v1/your-mock-id-here';

  Future<List<Map<String, dynamic>>> getRecommendedSchemes({
    String? gender,
    String? category,
    String? occupation,
    String? income,
  }) {
    return fetchSchemes({
      if (gender != null) 'gender': gender,
      if (category != null) 'category': category,
      if (occupation != null) 'occupation': occupation,
      if (income != null) 'income': income,
    });
  }

  Future<List<Map<String, dynamic>>> fetchSchemes(
    Map<String, dynamic> userProfile,
  ) async {
    try {
      final Uri uri = Uri.parse(baseUrl).replace(
        queryParameters: userProfile.map(
          (String key, dynamic value) => MapEntry(key, value.toString()),
        ),
      );

      final http.Response response = await http.get(uri);

      if (response.statusCode == 200) {
        final dynamic decodedBody = json.decode(response.body);

        if (decodedBody is List) {
          return decodedBody
              .whereType<Map>()
              .map(
                (dynamic item) =>
                    _attachSchemeId(Map<String, dynamic>.from(item)),
              )
              .toList();
        }

        throw Exception('Invalid response format');
      }

      throw Exception('Failed to load schemes');
    } catch (_) {
      return _fallbackSchemes();
    }
  }

  List<Map<String, dynamic>> _fallbackSchemes() {
    return _attachSchemeIds([
      {
        'id': 'scheme_pm_kisan',
        'name': 'PM Kisan',
        'description':
            'Income support scheme for eligible farmer families across India.',
        'category': 'Agriculture',
        'benefit': 'Direct income support',
        'deadline': '2026-05-30',
        'incomeLimit': '200000',
        'eligibleGender': 'All',
        'eligibleCategories': ['General', 'OBC', 'SC', 'ST'],
        'applicationUrl': 'https://pmkisan.gov.in/',
      },
      {
        'id': 'scheme_ayushman_bharat',
        'name': 'Ayushman Bharat',
        'description':
            'Health coverage scheme offering financial protection for hospital care.',
        'category': 'Health',
        'benefit': 'Health insurance coverage',
        'deadline': '2026-06-15',
        'incomeLimit': '500000',
        'eligibleGender': 'All',
        'eligibleCategories': ['General', 'OBC', 'SC', 'ST'],
        'applicationUrl': 'https://beneficiary.nha.gov.in/',
      },
      {
        'id': 'scheme_pmay',
        'name': 'PMAY',
        'description':
            'Housing assistance for eligible families to build or improve homes.',
        'category': 'Housing',
        'benefit': 'Affordable housing support',
        'deadline': '2026-06-10',
        'incomeLimit': '300000',
        'eligibleGender': 'Female',
        'eligibleCategories': ['OBC', 'SC', 'ST'],
        'applicationUrl': 'https://pmaymis.gov.in/',
      },
    ]);
  }

  List<Map<String, dynamic>> _attachSchemeIds(
    List<Map<String, dynamic>> schemes,
  ) {
    return schemes.map(_attachSchemeId).toList();
  }

  Map<String, dynamic> _attachSchemeId(Map<String, dynamic> scheme) {
    final Map<String, dynamic> normalized = Map<String, dynamic>.from(scheme);
    normalized['id'] = _buildSchemeId(normalized);
    return normalized;
  }

  String _buildSchemeId(Map<String, dynamic> scheme) {
    final String existingId = (scheme['id']?.toString().trim() ?? '');
    if (existingId.isNotEmpty) {
      return existingId;
    }

    final String base = <String>[
      scheme['name']?.toString().trim() ?? '',
      scheme['category']?.toString().trim() ?? '',
      scheme['benefit']?.toString().trim() ?? '',
      scheme['deadline']?.toString().trim() ?? '',
    ].where((String value) => value.isNotEmpty).join('|').toLowerCase();

    if (base.isEmpty) {
      return 'scheme_unknown';
    }

    return 'scheme_${base64Url.encode(utf8.encode(base)).replaceAll('=', '')}';
  }
}
