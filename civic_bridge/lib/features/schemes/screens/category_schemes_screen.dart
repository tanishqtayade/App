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
    if (widget.categoryIcon == Icons.local_hospital) {
      return const [
        _SchemeItem(
          title: 'Ayushman Health Cover',
          description:
              'Provides essential medical support for eligible families across India.',
        ),
        _SchemeItem(
          title: 'Maternal Care Support',
          description:
              'Helps mothers access safe pregnancy care, nutrition, and follow-up services.',
        ),
        _SchemeItem(
          title: 'Free Medicine Access',
          description:
              'Supports low-cost and free medicine availability at public health facilities.',
        ),
        _SchemeItem(
          title: 'Village Health Outreach',
          description:
              'Expands doorstep health awareness and basic screening in rural areas.',
        ),
      ];
    }

    if (widget.categoryIcon == Icons.agriculture) {
      return const [
        _SchemeItem(
          title: 'Smart Irrigation Grant',
          description:
              'Helps farmers adopt water-saving irrigation tools and modern farm systems.',
        ),
        _SchemeItem(
          title: 'Crop Support Benefit',
          description:
              'Provides financial support for eligible crop expenses and seasonal planning.',
        ),
        _SchemeItem(
          title: 'Seed & Fertilizer Aid',
          description:
              'Assists small farmers with inputs needed for healthy crop production.',
        ),
        _SchemeItem(
          title: 'Agri Training Program',
          description:
              'Offers practical guidance on yields, soil health, and farm productivity.',
        ),
      ];
    }

    if (widget.categoryIcon == Icons.house) {
      return const [
        _SchemeItem(
          title: 'Affordable Home Scheme',
          description:
              'Supports eligible families in building safe and stable homes.',
        ),
        _SchemeItem(
          title: 'Rural Housing Aid',
          description:
              'Provides housing assistance to improve living conditions in villages.',
        ),
        _SchemeItem(
          title: 'Renovation Grant',
          description:
              'Helps households repair and upgrade older homes with basic improvements.',
        ),
        _SchemeItem(
          title: 'Sanitation Upgrade Support',
          description:
              'Encourages cleaner, healthier homes with essential sanitation upgrades.',
        ),
      ];
    }

    return const [
      _SchemeItem(
        title: 'Scholarship Support',
        description:
            'Helps eligible students continue studies with financial assistance.',
      ),
      _SchemeItem(
        title: 'Digital Classroom Grant',
        description:
            'Supports schools in adopting digital tools and modern learning access.',
      ),
      _SchemeItem(
        title: 'Free Books Program',
        description:
            'Provides learning materials to reduce the cost of school supplies for families.',
      ),
      _SchemeItem(
        title: 'Skill Development Pathway',
        description:
            'Offers training options that help learners prepare for future work opportunities.',
      ),
    ];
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
  const _SchemeItem({required this.title, required this.description});

  final String title;
  final String description;
}
