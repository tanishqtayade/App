import 'package:flutter/material.dart';

class SchemeMatchResult {
  const SchemeMatchResult({
    required this.score,
    required this.isProfileAvailable,
    required this.criteria,
  });

  final int score;
  final bool isProfileAvailable;
  final List<SchemeMatchCriterionResult> criteria;

  bool get isLowMatch => isProfileAvailable && score < 50;

  List<String> get mismatchReasons {
    return criteria
        .where((SchemeMatchCriterionResult item) => !item.matched)
        .map((SchemeMatchCriterionResult item) => item.reason)
        .whereType<String>()
        .where((String reason) => reason.trim().isNotEmpty)
        .toList(growable: false);
  }

  String get badgeLabel {
    return isProfileAvailable ? '$score% Match' : 'Profile Needed';
  }
}

class SchemeMatchCriterionResult {
  const SchemeMatchCriterionResult({
    required this.title,
    required this.matched,
    this.profileLabel,
    this.requirementLabel,
    this.reason,
  });

  final String title;
  final bool matched;
  final String? profileLabel;
  final String? requirementLabel;
  final String? reason;
}

class SchemeMatchBadge extends StatelessWidget {
  const SchemeMatchBadge({super.key, required this.result});

  final SchemeMatchResult result;

  @override
  Widget build(BuildContext context) {
    final Color color = _scoreColor(result);
    final double progress = result.isProfileAvailable ? result.score / 100 : 0;

    return SizedBox(
      width: 66,
      height: 66,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 66,
            height: 66,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 5,
              backgroundColor: color.withValues(alpha: 0.14),
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                result.isProfileAvailable ? '${result.score}%' : '--',
                style: TextStyle(
                  fontSize: result.isProfileAvailable ? 16 : 18,
                  fontWeight: FontWeight.w800,
                  color: color,
                  height: 1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                result.isProfileAvailable ? 'Match' : 'Profile',
                style: const TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                  height: 1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class SchemeMatchSummary extends StatelessWidget {
  const SchemeMatchSummary({
    super.key,
    required this.result,
    this.onWhyPressed,
  });

  final SchemeMatchResult result;
  final VoidCallback? onWhyPressed;

  @override
  Widget build(BuildContext context) {
    final bool showWhyButton = result.isLowMatch && onWhyPressed != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SchemeMatchBadge(result: result),
        if (showWhyButton) ...[
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: onWhyPressed,
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              foregroundColor: const Color(0xFFB91C1C),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            icon: const Icon(Icons.help_outline_rounded, size: 16),
            label: const Text(
              'Why?',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ],
    );
  }
}

SchemeMatchResult compareProfileToScheme({
  required Map<String, dynamic>? profile,
  required Map<String, dynamic> scheme,
}) {
  if (profile == null) {
    return const SchemeMatchResult(
      score: 0,
      isProfileAvailable: false,
      criteria: <SchemeMatchCriterionResult>[],
    );
  }

  int matchedWeight = 0;
  int availableWeight = 0;
  final List<SchemeMatchCriterionResult> criteria =
      <SchemeMatchCriterionResult>[];

  final _ProfileSnapshot profileSnapshot = _ProfileSnapshot.fromMap(profile);

  final _RequirementSet incomeRequirement = _extractIncomeRequirement(scheme);
  if (incomeRequirement.hasRequirement) {
    availableWeight += _incomeWeight;
    final bool matchesIncome =
        profileSnapshot.income != null &&
        profileSnapshot.income! <= incomeRequirement.maximumValue!;
    if (matchesIncome) {
      matchedWeight += _incomeWeight;
    }

    criteria.add(
      SchemeMatchCriterionResult(
        title: 'Income',
        matched: matchesIncome,
        profileLabel: profileSnapshot.incomeLabel,
        requirementLabel: incomeRequirement.displayLabel,
        reason: matchesIncome
            ? null
            : profileSnapshot.income == null
            ? 'Your profile does not include an annual income yet.'
            : 'Your annual income of ${profileSnapshot.incomeLabel} is above the scheme limit of ${incomeRequirement.displayLabel}.',
      ),
    );
  }

  final _RequirementSet categoryRequirement = _extractCategoryRequirement(
    scheme,
  );
  if (categoryRequirement.hasRequirement) {
    availableWeight += _categoryWeight;
    final bool matchesCategory =
        profileSnapshot.category != null &&
        _matchesCategory(
          profileSnapshot.category!,
          categoryRequirement.normalizedValues,
        );
    if (matchesCategory) {
      matchedWeight += _categoryWeight;
    }

    criteria.add(
      SchemeMatchCriterionResult(
        title: 'Category',
        matched: matchesCategory,
        profileLabel: profileSnapshot.categoryLabel,
        requirementLabel: categoryRequirement.displayLabel,
        reason: matchesCategory
            ? null
            : profileSnapshot.category == null
            ? 'Your profile does not include a category yet.'
            : 'Your category ${profileSnapshot.categoryLabel} does not match the scheme requirement of ${categoryRequirement.displayLabel}.',
      ),
    );
  }

  final _RequirementSet genderRequirement = _extractGenderRequirement(scheme);
  if (genderRequirement.hasRequirement) {
    availableWeight += _genderWeight;
    final bool matchesGender =
        profileSnapshot.gender != null &&
        _matchesGender(
          profileSnapshot.gender!,
          genderRequirement.normalizedValues,
        );
    if (matchesGender) {
      matchedWeight += _genderWeight;
    }

    criteria.add(
      SchemeMatchCriterionResult(
        title: 'Gender',
        matched: matchesGender,
        profileLabel: profileSnapshot.genderLabel,
        requirementLabel: genderRequirement.displayLabel,
        reason: matchesGender
            ? null
            : profileSnapshot.gender == null
            ? 'Your profile does not include a gender yet.'
            : 'Your gender ${profileSnapshot.genderLabel} does not match the scheme requirement of ${genderRequirement.displayLabel}.',
      ),
    );
  }

  final int score = availableWeight == 0
      ? 100
      : ((matchedWeight / availableWeight) * 100).round();

  return SchemeMatchResult(
    score: score.clamp(0, 100),
    isProfileAvailable: true,
    criteria: criteria,
  );
}

Future<void> showSchemeMatchWhySheet(
  BuildContext context, {
  required String schemeName,
  required SchemeMatchResult result,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (BuildContext sheetContext) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE2E8F0),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Why is this a low match?',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                schemeName,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: 16),
              ...result.criteria.map((SchemeMatchCriterionResult item) {
                final Color accentColor = item.matched
                    ? const Color(0xFF15803D)
                    : const Color(0xFFB91C1C);
                final IconData icon = item.matched
                    ? Icons.check_circle_rounded
                    : Icons.cancel_rounded;

                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: item.matched
                          ? const Color(0xFFF0FDF4)
                          : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: item.matched
                            ? const Color(0xFFBBF7D0)
                            : const Color(0xFFFECACA),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, color: accentColor, size: 20),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: accentColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.matched
                                    ? 'Profile: ${item.profileLabel ?? 'Available'} matches ${item.requirementLabel ?? 'the scheme requirement'}.'
                                    : item.reason ??
                                          'This profile detail does not match the scheme.',
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.4,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
              if (result.criteria.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Text(
                    'This scheme does not list enough requirements to explain the mismatch in detail.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: Color(0xFF475569),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

const int _incomeWeight = 40;
const int _categoryWeight = 30;
const int _genderWeight = 30;

class _ProfileSnapshot {
  const _ProfileSnapshot({
    required this.gender,
    required this.category,
    required this.income,
    required this.genderLabel,
    required this.categoryLabel,
    required this.incomeLabel,
  });

  final String? gender;
  final String? category;
  final double? income;
  final String? genderLabel;
  final String? categoryLabel;
  final String? incomeLabel;

  factory _ProfileSnapshot.fromMap(Map<String, dynamic> profile) {
    final String? genderLabel = _firstNonEmptyString(profile, <String>[
      'gender',
    ]);
    final String? categoryLabel = _firstNonEmptyString(profile, <String>[
      'category',
    ]);
    final String? incomeLabel = _firstNonEmptyString(profile, <String>[
      'income',
    ]);

    return _ProfileSnapshot(
      gender: _normalizeGender(genderLabel),
      category: _normalizeCategory(categoryLabel),
      income: _parseIncomeValue(incomeLabel),
      genderLabel: genderLabel,
      categoryLabel: categoryLabel,
      incomeLabel: incomeLabel,
    );
  }
}

class _RequirementSet {
  const _RequirementSet({
    required this.hasRequirement,
    required this.displayLabel,
    required this.normalizedValues,
    this.maximumValue,
  });

  final bool hasRequirement;
  final String displayLabel;
  final Set<String> normalizedValues;
  final double? maximumValue;
}

_RequirementSet _extractIncomeRequirement(Map<String, dynamic> scheme) {
  for (final String key in <String>[
    'incomeLimit',
    'income_limit',
    'annualIncomeLimit',
    'maxIncome',
    'familyIncomeLimit',
    'eligibilityIncome',
    'incomeEligibility',
    'maxAnnualIncome',
  ]) {
    final dynamic rawValue = scheme[key];
    if (rawValue == null) {
      continue;
    }

    final double? value = _parseIncomeValue(rawValue);
    if (value == null) {
      continue;
    }

    return _RequirementSet(
      hasRequirement: true,
      displayLabel: _formatCurrency(value),
      normalizedValues: <String>{},
      maximumValue: value,
    );
  }

  return const _RequirementSet(
    hasRequirement: false,
    displayLabel: '',
    normalizedValues: <String>{},
  );
}

_RequirementSet _extractCategoryRequirement(Map<String, dynamic> scheme) {
  final Set<String> rawValues = <String>{};
  final Set<String> normalizedValues = <String>{};

  for (final String key in <String>[
    'eligibleCategory',
    'eligibleCategories',
    'categoryEligibility',
    'categoryEligibilityList',
    'caste',
    'casteCategory',
    'casteCategories',
    'reservedFor',
    'targetCategory',
    'targetCategories',
    'beneficiaryCategory',
  ]) {
    final dynamic rawValue = scheme[key];
    _collectDelimitedValues(
      rawValue,
      rawValues: rawValues,
      normalizedValues: normalizedValues,
      normalizer: _normalizeCategory,
    );
  }

  return _RequirementSet(
    hasRequirement: normalizedValues.isNotEmpty,
    displayLabel: _displaySet(rawValues),
    normalizedValues: normalizedValues,
  );
}

_RequirementSet _extractGenderRequirement(Map<String, dynamic> scheme) {
  final Set<String> rawValues = <String>{};
  final Set<String> normalizedValues = <String>{};

  for (final String key in <String>[
    'gender',
    'eligibleGender',
    'eligibleGenders',
    'targetGender',
    'beneficiaryGender',
    'genderEligibility',
  ]) {
    final dynamic rawValue = scheme[key];
    _collectDelimitedValues(
      rawValue,
      rawValues: rawValues,
      normalizedValues: normalizedValues,
      normalizer: _normalizeGender,
    );
  }

  return _RequirementSet(
    hasRequirement: normalizedValues.isNotEmpty,
    displayLabel: _displaySet(rawValues),
    normalizedValues: normalizedValues,
  );
}

void _collectDelimitedValues(
  dynamic rawValue, {
  required Set<String> rawValues,
  required Set<String> normalizedValues,
  required String Function(String value) normalizer,
}) {
  if (rawValue is Iterable) {
    for (final dynamic item in rawValue) {
      final String rawText = item?.toString().trim() ?? '';
      if (rawText.isEmpty) {
        continue;
      }

      rawValues.add(rawText);
      final String normalized = normalizer(rawText);
      if (normalized.isNotEmpty) {
        normalizedValues.add(normalized);
      }
    }
    return;
  }

  if (rawValue is String) {
    for (final String part in rawValue.split(RegExp(r'[,/|]|and'))) {
      final String rawText = part.trim();
      if (rawText.isEmpty) {
        continue;
      }

      rawValues.add(rawText);
      final String normalized = normalizer(rawText);
      if (normalized.isNotEmpty) {
        normalizedValues.add(normalized);
      }
    }
    return;
  }

  if (rawValue != null) {
    final String rawText = rawValue.toString().trim();
    if (rawText.isEmpty) {
      return;
    }

    rawValues.add(rawText);
    final String normalized = normalizer(rawText);
    if (normalized.isNotEmpty) {
      normalizedValues.add(normalized);
    }
  }
}

String _displaySet(Set<String> values) {
  if (values.isEmpty) {
    return '';
  }

  if (values.length == 1) {
    return values.first;
  }

  return values.join(', ');
}

String _normalizeCategory(dynamic value) {
  final String normalized = value?.toString().trim().toLowerCase() ?? '';
  if (normalized.isEmpty) {
    return '';
  }

  final String cleaned = normalized.replaceAll(RegExp(r'[^a-z0-9]+'), ' ');
  if (cleaned == 'all' ||
      cleaned == 'any' ||
      cleaned == 'everyone' ||
      cleaned == 'general') {
    return 'all';
  }

  return cleaned.trim();
}

String _normalizeGender(dynamic value) {
  final String normalized = value?.toString().trim().toLowerCase() ?? '';
  if (normalized.isEmpty) {
    return '';
  }

  if (normalized.contains('all') ||
      normalized.contains('any') ||
      normalized.contains('everyone')) {
    return 'all';
  }

  if (normalized.contains('female') ||
      normalized.contains('woman') ||
      normalized.contains('women')) {
    return 'female';
  }

  if (normalized.contains('male') ||
      normalized.contains('man') ||
      normalized.contains('men')) {
    return 'male';
  }

  if (normalized.contains('trans')) {
    return 'transgender';
  }

  return normalized.replaceAll(RegExp(r'[^a-z]+'), '').trim();
}

bool _matchesCategory(String userCategory, Set<String> eligibleCategories) {
  for (final String category in eligibleCategories) {
    if (category == 'all') {
      return true;
    }

    if (category == userCategory ||
        category.contains(userCategory) ||
        userCategory.contains(category)) {
      return true;
    }
  }

  return false;
}

bool _matchesGender(String userGender, Set<String> eligibleGenders) {
  for (final String gender in eligibleGenders) {
    if (gender == 'all') {
      return true;
    }

    if (gender == userGender ||
        gender.contains(userGender) ||
        userGender.contains(gender)) {
      return true;
    }
  }

  return false;
}

String? _firstNonEmptyString(Map<String, dynamic> values, List<String> keys) {
  for (final String key in keys) {
    final String rawText = values[key]?.toString().trim() ?? '';
    if (rawText.isNotEmpty) {
      return rawText;
    }
  }

  return null;
}

String _formatCurrency(double value) {
  final String digits = value.round().abs().toString();
  final StringBuffer buffer = StringBuffer('₹');

  if (digits.length <= 3) {
    buffer.write(digits);
    return buffer.toString();
  }

  final String lastThree = digits.substring(digits.length - 3);
  String remaining = digits.substring(0, digits.length - 3);
  final List<String> leadingGroups = <String>[];

  while (remaining.length > 2) {
    leadingGroups.insert(0, remaining.substring(remaining.length - 2));
    remaining = remaining.substring(0, remaining.length - 2);
  }

  if (remaining.isNotEmpty) {
    leadingGroups.insert(0, remaining);
  }

  buffer.write(leadingGroups.join(','));
  buffer.write(',');
  buffer.write(lastThree);
  return buffer.toString();
}

double? _parseIncomeValue(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }

  final String rawValue = value?.toString().trim() ?? '';
  if (rawValue.isEmpty) {
    return null;
  }

  final String normalized = rawValue.toLowerCase().replaceAll(',', '');
  final List<double> values = RegExp(r'(\d+(?:\.\d+)?)')
      .allMatches(normalized)
      .map((Match match) => double.parse(match.group(1)!))
      .toList();

  if (values.isEmpty) {
    return null;
  }

  double parsedValue = values.last;
  if (normalized.contains('lakh')) {
    parsedValue *= 100000;
  } else if (normalized.contains('crore')) {
    parsedValue *= 10000000;
  } else if (normalized.contains('thousand')) {
    parsedValue *= 1000;
  }

  if (normalized.contains('above') ||
      normalized.contains('over') ||
      normalized.contains('more than') ||
      normalized.contains('greater than')) {
    parsedValue += 1;
  }

  return parsedValue;
}

Color _scoreColor(SchemeMatchResult result) {
  if (!result.isProfileAvailable) {
    return const Color(0xFF64748B);
  }

  if (result.score >= 80) {
    return const Color(0xFF15803D);
  }

  if (result.score >= 50) {
    return const Color(0xFFD97706);
  }

  return const Color(0xFFB91C1C);
}
