import 'package:cloud_firestore/cloud_firestore.dart';

class Scheme {
  const Scheme({
    this.id,
    required this.name,
    required this.description,
    required this.category,
    required this.benefit,
    required this.portalUrl,
    this.eligibleGender,
    this.eligibleGenders = const <String>[],
    this.strictStates = const <String>[],
    this.eligibleCategories = const <String>[],
    this.eligibleOccupations = const <String>[],
    this.rules = const <String, dynamic>{},
    this.minAge,
    this.maxAge,
    this.maxAnnualIncome,
    this.deadline,
  });

  final String? id;
  final String name;
  final String description;
  final String category;
  final String benefit;
  final String portalUrl;
  final String? eligibleGender;
  final List<String> eligibleGenders;
  final List<String> strictStates;
  final List<String> eligibleCategories;
  final List<String> eligibleOccupations;
  final Map<String, dynamic> rules;
  final int? minAge;
  final int? maxAge;
  final double? maxAnnualIncome;
  final String? deadline;

  factory Scheme.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final Map<String, dynamic> data = doc.data() ?? <String, dynamic>{};
    return Scheme.fromMap(<String, dynamic>{
      'id': doc.id,
      ...data,
    });
  }

  factory Scheme.fromMap(Map<String, dynamic> map) {
    final List<String> eligibleGenders = <String>[
      ..._stringListFrom(map['eligibleGenders']),
      ..._stringListFrom(map['eligibleGender']),
    ];
    final Map<String, dynamic> rules = _rulesFromMap(map);

    return Scheme(
      id: map['id']?.toString(),
      name: map['name']?.toString() ?? '',
      description: map['description']?.toString() ?? '',
      category: map['category']?.toString() ?? '',
      benefit: map['benefit']?.toString() ?? '',
      portalUrl: (map['portalUrl'] ?? map['applicationUrl'])?.toString() ?? '',
      eligibleGender: map['eligibleGender']?.toString(),
      eligibleGenders: eligibleGenders.toSet().toList(growable: false),
      strictStates: _stringListFrom(
        map['strictStates'] ?? map['eligibleStates'] ?? map['states'],
      ),
      eligibleCategories: _stringListFrom(
        map['eligibleCategories'] ??
            map['categoryEligibility'] ??
            map['beneficiaryCategory'],
      ),
      eligibleOccupations: _stringListFrom(
        map['eligibleOccupations'] ?? map['occupationEligibility'],
      ),
      minAge: _intFrom(map['minAge'] ?? map['ageMin'] ?? map['minimumAge']),
      maxAge: _intFrom(map['maxAge'] ?? map['ageMax'] ?? map['maximumAge']),
      maxAnnualIncome: _doubleFrom(
        map['maxAnnualIncome'] ??
            map['incomeLimit'] ??
            map['annualIncomeLimit'],
      ),
      rules: rules,
      deadline: map['deadline']?.toString(),
    );
  }

  Map<String, dynamic> toMap() {
    final Map<String, dynamic> rulesMap = <String, dynamic>{
      ...rules,
      if (minAge != null) 'minAge': minAge,
      if (maxAge != null) 'maxAge': maxAge,
      if (maxAnnualIncome != null) 'maxIncome': maxAnnualIncome,
      if (strictStates.isNotEmpty) 'requiredState': strictStates.first,
      if (eligibleGenders.isNotEmpty) 'targetGender': eligibleGenders.first,
      if (eligibleCategories.isNotEmpty)
        'requiredCategory': eligibleCategories.first,
      if (eligibleOccupations.isNotEmpty)
        'requiredOccupation': eligibleOccupations.first,
    };

    return <String, dynamic>{
      if (id != null && id!.trim().isNotEmpty) 'id': id,
      'name': name,
      'description': description,
      'category': category,
      'benefit': benefit,
      'portalUrl': portalUrl,
      if (eligibleGender != null && eligibleGender!.trim().isNotEmpty)
        'eligibleGender': eligibleGender,
      if (eligibleGenders.isNotEmpty) 'eligibleGenders': eligibleGenders,
      if (strictStates.isNotEmpty) 'strictStates': strictStates,
      if (eligibleCategories.isNotEmpty)
        'eligibleCategories': eligibleCategories,
      if (eligibleOccupations.isNotEmpty)
        'eligibleOccupations': eligibleOccupations,
      if (rulesMap.isNotEmpty) 'rules': rulesMap,
      if (minAge != null) 'minAge': minAge,
      if (maxAge != null) 'maxAge': maxAge,
      if (maxAnnualIncome != null) 'maxAnnualIncome': maxAnnualIncome,
      if (deadline != null && deadline!.trim().isNotEmpty) 'deadline': deadline,
      'applicationUrl': portalUrl,
    };
  }
}

List<String> _stringListFrom(dynamic value) {
  if (value == null) {
    return <String>[];
  }

  if (value is Iterable) {
    return value
        .whereType<Object>()
        .map((Object item) => item.toString().trim())
        .where((String item) => item.isNotEmpty)
        .toList(growable: false);
  }

  final String rawValue = value.toString().trim();
  if (rawValue.isEmpty) {
    return <String>[];
  }

  return rawValue
      .split(',')
      .map((String item) => item.trim())
      .where((String item) => item.isNotEmpty)
      .toList(growable: false);
}

int? _intFrom(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.round();
  }

  final String rawValue = value?.toString().trim() ?? '';
  if (rawValue.isEmpty) {
    return null;
  }

  final double? parsed = double.tryParse(rawValue.replaceAll(',', ''));
  return parsed?.round();
}

double? _doubleFrom(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }

  final String rawValue = value?.toString().trim() ?? '';
  if (rawValue.isEmpty) {
    return null;
  }

  final String normalized = rawValue.replaceAll(',', '');
  return double.tryParse(normalized);
}

Map<String, dynamic> _rulesFromMap(Map<String, dynamic> map) {
  final dynamic rawRules = map['rules'];
  if (rawRules is Map) {
    return _normalizeRulesMap(Map<String, dynamic>.from(rawRules));
  }

  return _normalizeRulesMap(<String, dynamic>{
    if (map['minAge'] != null) 'minAge': map['minAge'],
    if (map['maxAge'] != null) 'maxAge': map['maxAge'],
    if (map['maxIncome'] != null) 'maxIncome': map['maxIncome'],
    if (map['maxAnnualIncome'] != null) 'maxIncome': map['maxAnnualIncome'],
    if (map['requiredState'] != null) 'requiredState': map['requiredState'],
    if (map['targetGender'] != null) 'targetGender': map['targetGender'],
    if (map['requiredCategory'] != null) 'requiredCategory': map['requiredCategory'],
    if (map['requiredOccupation'] != null)
      'requiredOccupation': map['requiredOccupation'],
  });
}

Map<String, dynamic> _normalizeRulesMap(Map<String, dynamic> rules) {
  return <String, dynamic>{
    if (rules['minAge'] != null) 'minAge': _intFrom(rules['minAge']),
    if (rules['maxAge'] != null) 'maxAge': _intFrom(rules['maxAge']),
    if (rules['maxIncome'] != null)
      'maxIncome': _doubleFrom(rules['maxIncome']),
    if (rules['requiredState'] != null)
      'requiredState': rules['requiredState'].toString(),
    if (rules['targetGender'] != null)
      'targetGender': rules['targetGender'].toString(),
    if (rules['requiredCategory'] != null)
      'requiredCategory': rules['requiredCategory'].toString(),
    if (rules['requiredOccupation'] != null)
      'requiredOccupation': rules['requiredOccupation'].toString(),
  };
}

// --- REAL GOVERNMENT SCHEMES DATA ---
final List<Scheme> governmentSchemes = [
  const Scheme(
    id: 'health_01',
    name: 'Ayushman Bharat (PM-JAY)',
    description:
        'Health cover of ₹5 lakhs per family per year for secondary and tertiary care hospitalization.',
    category: 'Health',
    benefit: 'Up to ₹5 Lakhs Health Cover',
    portalUrl: 'https://pmjay.gov.in/',
    maxAnnualIncome: 500000.0,
    eligibleCategories: <String>['BPL', 'EWS', 'SECC'],
    rules: <String, dynamic>{
      'maxIncome': 500000.0,
      'requiredState': 'All',
      'targetGender': 'All',
      'requiredCategory': 'All',
      'requiredOccupation': 'All',
    },
  ),
  const Scheme(
    id: 'agri_01',
    name: 'PM-KISAN',
    description:
        'Minimum income support for all landholding farmer families across the country.',
    category: 'Agriculture',
    benefit: '₹6,000 per year',
    portalUrl: 'https://pmkisan.gov.in/',
    eligibleOccupations: <String>['Farmer', 'Agriculture'],
    maxAnnualIncome: 2000000.0,
    rules: <String, dynamic>{
      'maxIncome': 2000000.0,
      'requiredState': 'All',
      'targetGender': 'All',
      'requiredCategory': 'All',
      'requiredOccupation': 'Farmer',
    },
  ),
  const Scheme(
    id: 'housing_01',
    name: 'Pradhan Mantri Awas Yojana (PMAY)',
    description:
        'Affordable housing for the urban and rural poor, providing pucca houses with basic amenities.',
    category: 'Housing',
    benefit: 'Subsidized Housing / Loan Subsidy',
    portalUrl: 'https://pmaymis.gov.in/',
    eligibleCategories: <String>['EWS', 'LIG', 'MIG'],
    maxAnnualIncome: 1800000.0,
    rules: <String, dynamic>{
      'maxIncome': 1800000.0,
      'requiredState': 'All',
      'targetGender': 'All',
      'requiredCategory': 'EWS',
      'requiredOccupation': 'All',
    },
  ),
  const Scheme(
    id: 'edu_01',
    name: 'National Scholarship Portal (NSP)',
    description:
        'Centralized portal for applying to various government scholarships for students of all levels.',
    category: 'Education',
    benefit: 'Financial aid for education',
    portalUrl: 'https://scholarships.gov.in/',
    minAge: 18,
    maxAge: 30,
    eligibleCategories: <String>['Student'],
    rules: <String, dynamic>{
      'minAge': 18,
      'maxAge': 30,
      'maxIncome': 2000000.0,
      'requiredState': 'All',
      'targetGender': 'All',
      'requiredCategory': 'Student',
      'requiredOccupation': 'All',
    },
  ),
];