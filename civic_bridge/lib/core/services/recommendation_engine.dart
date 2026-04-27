import '../models/scheme.dart';
import '../models/user_profile.dart';

const double _ageWeight = 25;
const double _categoryWeight = 25;
const double _genderWeight = 15;
const double _occupationWeight = 10;

/// Strict knockouts:
/// - State: 0% if the user's state does not appear in [Scheme.strictStates].
/// - Income: 0% if the user's annual income exceeds [Scheme.maxAnnualIncome].
///
/// Soft scoring:
/// - Age range match: 25 points.
/// - Category match: 25 points.
/// - Gender match: 15 points.
/// - Occupation match: 10 points.
double calculateMatchPercentage(UserProfile user, Scheme rules) {
  if (!_passesStrictStateRule(user, rules) ||
      !_passesStrictIncomeRule(user, rules)) {
    return 0.0;
  }

  double matchedWeight = 0;
  double availableWeight = 0;

  if (rules.minAge != null || rules.maxAge != null) {
    availableWeight += _ageWeight;
    if (_matchesAge(user.age, rules.minAge, rules.maxAge)) {
      matchedWeight += _ageWeight;
    }
  }

  if (rules.eligibleCategories.isNotEmpty) {
    availableWeight += _categoryWeight;
    if (_matchesAny(user.category, rules.eligibleCategories)) {
      matchedWeight += _categoryWeight;
    }
  }

  final List<String> eligibleGenders = <String>[
    ...rules.eligibleGenders,
    if (rules.eligibleGender != null) rules.eligibleGender!,
  ];
  if (eligibleGenders.isNotEmpty) {
    availableWeight += _genderWeight;
    if (_matchesAny(user.gender, eligibleGenders)) {
      matchedWeight += _genderWeight;
    }
  }

  if (rules.eligibleOccupations.isNotEmpty) {
    availableWeight += _occupationWeight;
    if (_matchesAny(user.occupation, rules.eligibleOccupations)) {
      matchedWeight += _occupationWeight;
    }
  }

  if (availableWeight == 0) {
    return 100.0;
  }

  return ((matchedWeight / availableWeight) * 100).clamp(0.0, 100.0);
}

bool _passesStrictStateRule(UserProfile user, Scheme rules) {
  if (rules.strictStates.isEmpty) {
    return true;
  }

  return _matchesAny(user.state, rules.strictStates);
}

bool _passesStrictIncomeRule(UserProfile user, Scheme rules) {
  final double? maxAnnualIncome = rules.maxAnnualIncome;
  if (maxAnnualIncome == null) {
    return true;
  }

  final double? income = user.annualIncome;
  return income != null && income <= maxAnnualIncome;
}

bool _matchesAge(int? age, int? minAge, int? maxAge) {
  if (age == null) {
    return false;
  }

  if (minAge != null && age < minAge) {
    return false;
  }

  if (maxAge != null && age > maxAge) {
    return false;
  }

  return true;
}

bool _matchesAny(String? userValue, List<String> allowedValues) {
  final String normalizedUserValue = _normalize(userValue);
  if (normalizedUserValue.isEmpty) {
    return false;
  }

  for (final String allowedValue in allowedValues) {
    if (_normalize(allowedValue) == normalizedUserValue) {
      return true;
    }
  }

  return false;
}

String _normalize(String? value) {
  return value?.trim().toLowerCase() ?? '';
}