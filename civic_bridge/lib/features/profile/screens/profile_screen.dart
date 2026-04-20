import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/services/app_language_provider.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/tts_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color _primaryColor = Color(0xFF156B3B);
  static const Color _textColor = Color(0xFF0F172A);
  static const Color _subTextColor = Color(0xFF64748B);
  static const Color _borderColor = Color(0xFFD8E0E8);

  String? selectedGender;
  String? selectedAgeGroup;
  String? selectedCategory;
  String? selectedMinority;
  String? selectedIncome;
  String? selectedOccupation;
  String? isDifferentlyAbled;
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadSavedProfile();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    TtsService().setLanguage(context.read<AppLanguageProvider>().ttsLocale);
  }

  Future<void> _loadSavedProfile() async {
    final Map<String, dynamic>? savedProfile = await StorageService()
        .getProfile();

    if (!mounted || savedProfile == null) {
      return;
    }

    setState(() {
      selectedGender = savedProfile['gender'] as String?;
      selectedAgeGroup = savedProfile['ageGroup'] as String?;
      selectedCategory = savedProfile['category'] as String?;
      selectedMinority = savedProfile['minority'] as String?;
      selectedIncome = savedProfile['income'] as String?;
      selectedOccupation = savedProfile['occupation'] as String?;
      isDifferentlyAbled = savedProfile['differentlyAbled'] as String?;
    });
  }

  Future<void> _speak(String text) async {
    await TtsService().speak(text);
  }

  Future<void> _changeLanguage(String languageCode) async {
    await context.read<AppLanguageProvider>().setLanguage(languageCode);
  }

  bool get _isProfileComplete {
    return selectedGender != null &&
        selectedAgeGroup != null &&
        selectedCategory != null &&
        selectedMinority != null &&
        selectedIncome != null &&
        selectedOccupation != null &&
        isDifferentlyAbled != null;
  }

  Map<String, dynamic> _buildUserProfile() {
    return <String, dynamic>{
      'gender': selectedGender,
      'ageGroup': selectedAgeGroup,
      'category': selectedCategory,
      'minority': selectedMinority,
      'income': selectedIncome,
      'occupation': selectedOccupation,
      'differentlyAbled': isDifferentlyAbled,
    };
  }

  void _showSnackBar({
    required String message,
    required Color backgroundColor,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  Future<void> _submitProfile() async {
    setState(() {
      isLoading = true;
    });

    try {
      if (!_isProfileComplete) {
        _showSnackBar(
          message: 'Please select all profile fields before saving.',
          backgroundColor: Colors.red.shade700,
        );
        return;
      }

      final Map<String, dynamic> userProfile = _buildUserProfile();
      await StorageService()
          .saveProfile(userProfile)
          .timeout(const Duration(seconds: 5));

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Profile saved successfully. Analyzing ${userProfile.length} fields...',
          ),
          backgroundColor: _primaryColor,
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      );
    } on TimeoutException catch (e) {
      print('Profile save timed out: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile save timed out. Please try again.'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      print('Error saving profile: $e');

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error saving profile: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
            margin: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Widget _buildQuestionCard(
    String questionText,
    List<String> options,
    String? currentValue,
    void Function(String) onSelected,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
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
                  questionText,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: _textColor,
                    height: 1.25,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => _speak(questionText),
                tooltip: 'Voice Box',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.orange.shade50,
                  foregroundColor: Colors.orange.shade800,
                  shape: const CircleBorder(),
                  padding: const EdgeInsets.all(10),
                ),
                icon: Icon(
                  Icons.volume_up_rounded,
                  color: Colors.orange.shade800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: options.map((option) {
              return _SelectionChip(
                label: option,
                selected: currentValue == option,
                onSelected: () => onSelected(option),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSettingsCard(AppLanguageProvider languageProvider) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Settings',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _textColor,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Choose the language used across the app and for AI voice output.',
            style: TextStyle(fontSize: 13, color: _subTextColor, height: 1.4),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            value: languageProvider.languageCode,
            onChanged: (value) {
              if (value != null) {
                _changeLanguage(value);
              }
            },
            items: AppLanguageProvider.supportedLanguages
                .map(
                  (option) => DropdownMenuItem<String>(
                    value: option.code,
                    child: Text(option.label),
                  ),
                )
                .toList(),
            decoration: InputDecoration(
              labelText: 'Select Language',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: _borderColor),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: _primaryColor, width: 1.2),
              ),
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppLanguageProvider languageProvider = context
        .watch<AppLanguageProvider>();

    return Scaffold(
        backgroundColor: const Color(0xFFF0F9FF),
      appBar: AppBar(
        title: const Text('Profile Builder'),
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildSettingsCard(languageProvider),
                const SizedBox(height: 16),
                _IntroCard(
                  onSpeak: () => _speak(
                    'Fill in your profile to get personalized Indian government scheme recommendations.',
                  ),
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Choose your gender',
                  const ['Male', 'Female', 'Transgender'],
                  selectedGender,
                  (value) {
                    setState(() {
                      selectedGender = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Select your age group',
                  const ['Under 18', '18-30', '31-50', 'Above 50'],
                  selectedAgeGroup,
                  (value) {
                    setState(() {
                      selectedAgeGroup = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Select your category',
                  const ['General', 'OBC', 'SC', 'ST'],
                  selectedCategory,
                  (value) {
                    setState(() {
                      selectedCategory = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Are you from a minority community?',
                  const ['Yes', 'No'],
                  selectedMinority,
                  (value) {
                    setState(() {
                      selectedMinority = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Select your annual income range',
                  const [
                    'Below 1 Lakh',
                    '1-2.5 Lakhs',
                    '2.5-5 Lakhs',
                    'Above 5 Lakhs',
                  ],
                  selectedIncome,
                  (value) {
                    setState(() {
                      selectedIncome = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Select your occupation',
                  const [
                    'Student',
                    'Farmer',
                    'Daily Wage',
                    'Salaried',
                    'Unemployed',
                  ],
                  selectedOccupation,
                  (value) {
                    setState(() {
                      selectedOccupation = value;
                    });
                  },
                ),
                const SizedBox(height: 16),
                _buildQuestionCard(
                  'Are you differently abled?',
                  const ['Yes', 'No'],
                  isDifferentlyAbled,
                  (value) {
                    setState(() {
                      isDifferentlyAbled = value;
                    });
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  height: 60,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : _submitProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      child: isLoading
                          ? const SizedBox(
                              key: ValueKey('loading'),
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.4,
                                valueColor: AlwaysStoppedAnimation<Color>(
                                  Colors.white,
                                ),
                              ),
                            )
                          : const Text(
                              key: ValueKey('label'),
                              'Save & Analyze Profile',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _IntroCard extends StatelessWidget {
  const _IntroCard({required this.onSpeak});

  final VoidCallback onSpeak;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _ProfileScreenState._borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7F2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: _ProfileScreenState._primaryColor,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'Complete these details to get personalized scheme eligibility and recommendations.',
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: _ProfileScreenState._subTextColor,
              ),
            ),
          ),
          IconButton(
            onPressed: onSpeak,
            tooltip: 'Voice Box',
            style: IconButton.styleFrom(
              backgroundColor: Colors.orange.shade50,
              foregroundColor: Colors.orange.shade800,
              shape: const CircleBorder(),
            ),
            icon: Icon(Icons.volume_up_rounded, color: Colors.orange.shade800),
          ),
        ],
      ),
    );
  }
}

class _SelectionChip extends StatelessWidget {
  const _SelectionChip({
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    const Color textColor = _ProfileScreenState._textColor;
    const Color borderColor = _ProfileScreenState._borderColor;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onSelected(),
      labelStyle: TextStyle(
        color: selected ? _ProfileScreenState._primaryColor : textColor,
        fontWeight: FontWeight.w600,
      ),
      backgroundColor: Colors.white,
      selectedColor: _ProfileScreenState._primaryColor.withValues(alpha: 0.08),
      side: BorderSide(
        color: selected ? _ProfileScreenState._primaryColor : borderColor,
        width: 1.2,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      showCheckmark: false,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    );
  }
}
