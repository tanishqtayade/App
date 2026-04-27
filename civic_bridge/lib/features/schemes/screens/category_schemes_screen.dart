import 'package:flutter/material.dart';

import '../../../core/services/tts_service.dart';

class CategorySchemesScreen extends StatefulWidget {
  const CategorySchemesScreen({
    super.key,
    required this.categoryName,
    required this.currentLangCode,
    required this.categoryIcon,
  });

  final String categoryName;
  final String currentLangCode;
  final IconData categoryIcon;

  @override
  State<CategorySchemesScreen> createState() => _CategorySchemesScreenState();
}

class _CategorySchemesScreenState extends State<CategorySchemesScreen> {
  static const Color _primaryColor = Color(0xFF156B3B);
  static const Color _backgroundColor = Color(0xFFF0F9FF);

  @override
  void initState() {
    super.initState();
    _setTtsLanguage();
  }

  @override
  void didUpdateWidget(covariant CategorySchemesScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentLangCode != widget.currentLangCode) {
      _setTtsLanguage();
    }
  }

  Future<void> _setTtsLanguage() async {
    await TtsService().setLanguage(_localeForLangCode(widget.currentLangCode));
  }

  String _localeForLangCode(String code) {
    switch (code) {
      case 'hi':
        return 'hi-IN';
      case 'mr':
        return 'mr-IN';
      case 'bn':
        return 'bn-IN';
      case 'te':
        return 'te-IN';
      case 'ta':
        return 'ta-IN';
      case 'gu':
        return 'gu-IN';
      case 'kn':
        return 'kn-IN';
      case 'ml':
        return 'ml-IN';
      case 'or':
        return 'or-IN';
      case 'pa':
        return 'pa-IN';
      case 'as':
        return 'as-IN';
      case 'ur':
        return 'ur-IN';
      case 'en':
      default:
        return 'en-IN';
    }
  }

  List<_SchemeItem> _schemesForCategory() {
    final String selectedCategory = widget.categoryName.trim().toLowerCase();

    final List<_SchemeItem> allSchemes = <_SchemeItem>[
      const _SchemeItem(
        category: 'health',
      title: 'Ayushman Bharat Yojana (PM-JAY)',
        description:
        'Provides up to ₹5 lakh per family per year for secondary and tertiary care hospitalization.',
      ),
      const _SchemeItem(
        category: 'health',
      title: 'Awaz Health Insurance Scheme',
        description:
        'Health insurance for migrant workers covering hospitalization support.',
      ),
      const _SchemeItem(
        category: 'agriculture',
      title: 'PM-KISAN (Pradhan Mantri Kisan Samman Nidhi)',
        description:
        'Provides ₹6000 per year as minimum income support for eligible farmers.',
      ),
      const _SchemeItem(
        category: 'agriculture',
      title: 'PM Fasal Bima Yojana (PMFBY)',
        description:
        'Crop insurance scheme that helps farmers manage losses from natural calamities and crop damage.',
      ),
      const _SchemeItem(
        category: 'housing',
      title: 'Pradhan Mantri Awas Yojana (PMAY)',
        description:
        'Provides affordable housing support for the urban and rural poor.',
      ),
      const _SchemeItem(
        category: 'housing',
      title: 'DDA Housing Scheme',
        description:
        'Offers flats at discounted rates for lower-income groups.',
      ),
      const _SchemeItem(
        category: 'education',
      title: 'PM SHRI Schools',
        description:
        'Upgrades existing schools to provide high-quality education.',
      ),
      const _SchemeItem(
        category: 'education',
      title: 'Sukanya Samriddhi Yojana',
        description:
        'Saving scheme for girl child education and marriage.',
      ),
    ];

    if (selectedCategory.isEmpty || selectedCategory == 'general') {
      return allSchemes;
    }

    return allSchemes
        .where((scheme) => scheme.category == selectedCategory)
        .toList();
  }

  Future<void> _speakText(String text) async {
    await TtsService().speak(text);
  }

  @override
  Widget build(BuildContext context) {
    final List<_SchemeItem> schemes = _schemesForCategory();

    return Scaffold(
      backgroundColor: _backgroundColor,
      appBar: AppBar(
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(widget.categoryName),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.orange.shade100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    onPressed: () async {
                      await _speakText(widget.categoryName);
                    },
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    icon: Icon(
                      Icons.volume_up_rounded,
                      color: Colors.orange.shade800,
                    ),
                    tooltip: 'Voice Box',
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Voice Box',
                    style: TextStyle(
                      color: Colors.orange.shade800,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: schemes.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 12,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      height: 72,
                      width: 72,
                      decoration: BoxDecoration(
                        color: const Color(0xFFE0F2FE),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Icon(
                        widget.categoryIcon,
                        size: 48,
                        color: _primaryColor,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.categoryName,
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF12201A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Explore related government schemes and listen to each one in a clear voice.',
                            style: TextStyle(
                              fontSize: 14,
                              color: Color(0xFF64748B),
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          final _SchemeItem scheme = schemes[index - 1];
          return Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 12,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 64,
                      width: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF2F7F3),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Icon(
                        Icons.account_balance_outlined,
                        color: _primaryColor,
                        size: 34,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scheme.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF12201A),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            scheme.description,
                            style: const TextStyle(
                              fontSize: 14,
                              color: Color(0xFF64748B),
                              height: 1.45,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: Colors.orange.shade100),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  height: 34,
                                  width: 34,
                                  decoration: BoxDecoration(
                                    color: Colors.orange.shade100,
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: () async {
                                      await _speakText(
                                        '${scheme.title}. ${scheme.description}',
                                      );
                                    },
                                    icon: Icon(
                                      Icons.volume_up_rounded,
                                      size: 18,
                                      color: Colors.orange.shade800,
                                    ),
                                    tooltip: 'Voice Box',
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Text(
                                  'Voice Box',
                                  style: TextStyle(
                                    color: Colors.orange.shade800,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SchemeItem {
  const _SchemeItem({
    required this.category,
    required this.title,
    required this.description,
  });

  final String category;
  final String title;
  final String description;
}
