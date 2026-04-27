class UserProfile {
  const UserProfile({
    this.age,
    this.ageGroup,
    this.annualIncome,
    this.state,
    this.category,
    this.gender,
    this.occupation,
    this.minority,
    this.differentlyAbled,
  });

  final int? age;
  final String? ageGroup;
  final double? annualIncome;
  final String? state;
  final String? category;
  final String? gender;
  final String? occupation;
  final String? minority;
  final bool? differentlyAbled;

  factory UserProfile.fromMap(Map<String, dynamic> map) {
    final String? ageGroup = map['ageGroup']?.toString().trim();

    return UserProfile(
      age: _intFrom(map['age']) ?? _ageFromGroup(ageGroup),
      ageGroup: ageGroup?.isEmpty == true ? null : ageGroup,
      annualIncome: _doubleFrom(map['annualIncome'] ?? map['income']),
      state: _stringFrom(map['state'] ?? map['residentialState']),
      category: _stringFrom(map['category']),
      gender: _stringFrom(map['gender']),
      occupation: _stringFrom(map['occupation']),
      minority: _stringFrom(map['minority']),
      differentlyAbled: _boolFrom(map['differentlyAbled']),
    );
  }

  Map<String, dynamic> toMap() {
    return <String, dynamic>{
      if (age != null) 'age': age,
      if (ageGroup != null && ageGroup!.trim().isNotEmpty) 'ageGroup': ageGroup,
      if (annualIncome != null) 'annualIncome': annualIncome,
      if (state != null && state!.trim().isNotEmpty) 'state': state,
      if (category != null && category!.trim().isNotEmpty) 'category': category,
      if (gender != null && gender!.trim().isNotEmpty) 'gender': gender,
      if (occupation != null && occupation!.trim().isNotEmpty)
        'occupation': occupation,
      if (minority != null && minority!.trim().isNotEmpty) 'minority': minority,
      if (differentlyAbled != null) 'differentlyAbled': differentlyAbled,
    };
  }
}

String? _stringFrom(dynamic value) {
  final String result = value?.toString().trim() ?? '';
  return result.isEmpty ? null : result;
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

  return int.tryParse(rawValue.replaceAll(RegExp(r'[^0-9-]'), ''));
}

double? _doubleFrom(dynamic value) {
  if (value is num) {
    return value.toDouble();
  }

  final String rawValue = value?.toString().trim() ?? '';
  if (rawValue.isEmpty) {
    return null;
  }

  final String normalized = rawValue.replaceAll(RegExp(r'[^0-9.-]'), '');
  return double.tryParse(normalized);
}

bool? _boolFrom(dynamic value) {
  if (value is bool) {
    return value;
  }

  final String rawValue = value?.toString().trim().toLowerCase() ?? '';
  if (rawValue.isEmpty) {
    return null;
  }

  if (rawValue == 'true' || rawValue == 'yes' || rawValue == '1') {
    return true;
  }

  if (rawValue == 'false' || rawValue == 'no' || rawValue == '0') {
    return false;
  }

  return null;
}

int? _ageFromGroup(String? ageGroup) {
  final String rawGroup = ageGroup?.trim() ?? '';
  if (rawGroup.isEmpty) {
    return null;
  }

  final Iterable<Match> matches = RegExp(r'\d+').allMatches(rawGroup);
  final List<int> values = matches
      .map((Match match) => int.tryParse(match.group(0) ?? ''))
      .whereType<int>()
      .toList(growable: false);

  if (values.isEmpty) {
    return null;
  }

  if (rawGroup.contains('+')) {
    return values.first;
  }

  if (values.length == 1) {
    return values.first;
  }

  return ((values.first + values.last) / 2).round();
}