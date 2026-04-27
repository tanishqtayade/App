import '../models/scheme.dart';

double calculateMatchPercentage(
  Map<String, dynamic> userProfile,
  Scheme scheme,
) {
  final Map<String, dynamic> rules = scheme.rules;

  final int? minAge = _intValue(rules['minAge']);
  final int? maxAge = _intValue(rules['maxAge']);
  final double? maxIncome = _doubleValue(
    rules['maxIncome'] ?? rules['maxAnnualIncome'],
  );
  final String requiredState = _normalizedString(rules['requiredState']);
  final String targetGender = _normalizedString(rules['targetGender']);
  final String requiredCategory = _normalizedString(rules['requiredCategory']);
  final String requiredOccupation = _normalizedString(
    rules['requiredOccupation'],
  );

  final int? userAge = _ageValue(userProfile);
  final double? userIncome = _doubleValue(
    userProfile['income'] ?? userProfile['annualIncome'],
  );
  final String userState = _normalizedString(
    userProfile['state'] ?? userProfile['residentialState'],
  );
  final String userGender = _normalizedString(userProfile['gender']);
  final String userCategory = _normalizedString(userProfile['category']);
  final String userOccupation = _normalizedString(userProfile['occupation']);

  if (minAge != null && (userAge == null || userAge < minAge)) {
    return 0.0;
  }

  if (maxAge != null && (userAge == null || userAge > maxAge)) {
    return 0.0;
  }

  if (maxIncome != null && userIncome != null && userIncome > maxIncome) {
    return 0.0;
  }

  if (requiredState.isNotEmpty && requiredState != 'all' && userState != requiredState) {
    return 0.0;
  }

  if (targetGender.isNotEmpty && targetGender != 'all' && userGender != targetGender) {
    return 0.0;
  }

  double score = 70.0;

  if (_isMatch(requiredOccupation, userOccupation)) {
    score += 15.0;
  }

  if (_isMatch(requiredCategory, userCategory)) {
    score += 15.0;
  }

  return score.clamp(0.0, 100.0);
}

bool _isMatch(String expected, String actual) {
  if (expected.isEmpty || expected == 'all') {
    return true;
  }

  return expected == actual;
}

String _normalizedString(dynamic value) {
  return value?.toString().trim().toLowerCase() ?? '';
}

int? _ageValue(Map<String, dynamic> userProfile) {
  final dynamic age = userProfile['age'];
  if (age is int) {
    return age;
  }

  if (age is num) {
    return age.round();
  }

  final String ageText = userProfile['ageGroup']?.toString().trim() ?? '';
  if (ageText.isEmpty) {
    return _intValue(age);
  }

  final Iterable<Match> matches = RegExp(r'\d+').allMatches(ageText);
  final List<int> values = matches
      .map((Match match) => int.tryParse(match.group(0) ?? ''))
      .whereType<int>()
      .toList(growable: false);

  if (values.isEmpty) {
    return _intValue(age);
  }

  if (ageText.contains('+')) {
    return values.first;
  }

  if (values.length == 1) {
    return values.first;
  }

  return ((values.first + values.last) / 2).round();
}

int? _intValue(dynamic value) {
  if (value is int) {
    return value;
  }

  if (value is num) {
    return value.round();
  }

  final String raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) {
    return null;
  }

  final String digitsOnly = raw.replaceAll(RegExp(r'[^0-9]'), '');
  return int.tryParse(digitsOnly);
}

double? _doubleValue(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }

  final String raw = value?.toString().trim() ?? '';
  if (raw.isEmpty) {
    return null;
  }

  final String normalized = raw.replaceAll(',', '');
  return double.tryParse(normalized.replaceAll(RegExp(r'[^0-9.]'), ''));
}