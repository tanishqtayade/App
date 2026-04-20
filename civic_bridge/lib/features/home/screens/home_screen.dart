import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import '../../../core/services/app_language_provider.dart';
import '../../../core/services/news_updates_service.dart';
import '../../../core/services/scheme_api_service.dart';
import '../../../core/services/scheme_match_service.dart';
import '../../../core/services/storage_service.dart';
import '../../../core/services/tts_service.dart';
import '../../ai_assistant/widgets/ai_bot_sheet.dart';
import '../../news/providers/news_updates_provider.dart';
import '../../notifications/screens/notification_screen.dart';
import '../../profile/screens/profile_screen.dart';
import '../../schemes/screens/category_schemes_screen.dart';
import '../../saved/providers/saved_schemes_provider.dart';
import '../widgets/scheme_detail_sheet.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.embeddedInDashboard = false});

  final bool embeddedInDashboard;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const Color _primaryColor = Color(0xFF156B3B);
  static const Color _backgroundColor = Color(0xFFF0F9FF);
  static final List<_LanguageOption> _languages = AppLanguageProvider
      .supportedLanguages
      .map(
        (option) => _LanguageOption(
          label: option.label,
          code: option.code,
          locale: option.locale,
        ),
      )
      .toList(growable: false);

  final TextEditingController _searchController = TextEditingController();
  final stt.SpeechToText _speechToText = stt.SpeechToText();

  late final Future<Map<String, dynamic>?> _profileFuture;
  late final Future<_RecommendationResult> _recommendationFuture;

  bool _speechAvailable = false;
  bool _isListeningForSearch = false;
  bool _sortByDeadline = false;

  String _searchQuery = '';
  String _selectedDiscoveryCategory = 'All';

  Widget _buildLegacyPageContent() {
    return Consumer<NewsUpdatesProvider>(
      builder: (context, newsUpdatesProvider, child) {
        return FutureBuilder<_RecommendationResult>(
          future: _recommendationFuture,
          builder: (context, snapshot) {
            return CustomScrollView(
              slivers: [
                _buildSliverAppBar(newsUpdatesProvider),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                    child: _buildVoiceBox(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: _buildCategoryChips(),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                    child: _buildLatestUpdatesSection(newsUpdatesProvider),
                  ),
                ),
                ..._buildPremiumSchemeSlivers(snapshot),
              ],
            );
          },
        );
      },
    );
  }

  SliverAppBar _buildSliverAppBar(NewsUpdatesProvider newsUpdatesProvider) {
    return SliverAppBar(
      floating: true,
      pinned: true,
      snap: true,
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF0F172A),
      surfaceTintColor: Colors.white,
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      toolbarHeight: 76,
      title: const Text(
        'Hello, Citizen 👋',
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w800,
          color: Color(0xFF0F172A),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: IconButton(
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Icon(Icons.notifications_none_rounded),
                if (newsUpdatesProvider.hasUnreadUpdates)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: Color(0xFFDC2626),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
            tooltip: 'Notifications',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => const NotificationScreen(),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  List<Widget> _buildPremiumSchemeSlivers(
    AsyncSnapshot<_RecommendationResult> snapshot,
  ) {
    final List<Widget> slivers = <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
          child: Row(
            children: [
              const Expanded(
                child: Text(
                  'Curated Schemes',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              if (snapshot.hasData && snapshot.data!.userProfile != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F7F2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Personalized',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF156B3B),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ];

    if (snapshot.connectionState == ConnectionState.waiting) {
      slivers.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: _LoadingSchemeCard(),
          ),
        ),
      );
      return slivers;
    }

    if (snapshot.hasError || !snapshot.hasData) {
      slivers.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: _EmptySchemeState(
              message: 'Unable to load schemes right now.',
            ),
          ),
        ),
      );
      return slivers;
    }

    final _RecommendationResult result = snapshot.data!;
    if (result.userProfile == null) {
      slivers.add(
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: _EmptySchemeState(
              message:
                  'Complete your profile to see personalized scheme matches.',
              onActionPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const ProfileScreen(),
                  ),
                );
              },
              actionLabel: 'Complete Profile',
            ),
          ),
        ),
      );
      return slivers;
    }

    final List<Map<String, dynamic>> matchedSchemes = _filterSchemes(
      result.matchedSchemes,
    );

    if (matchedSchemes.isEmpty) {
      slivers.add(
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 24),
            child: _EmptySchemeState(
              message: 'No schemes match your current filters.',
            ),
          ),
        ),
      );
      return slivers;
    }

    slivers.add(
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate((context, index) {
            final Map<String, dynamic> scheme = matchedSchemes[index];
            final String schemeId = _schemeId(scheme);
            final SchemeMatchResult matchResult = compareProfileToScheme(
              profile: result.userProfile,
              scheme: scheme,
            );

            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _PremiumSchemeCard(
                schemeId: schemeId,
                scheme: scheme,
                matchResult: matchResult,
                onWhyPressed: matchResult.isLowMatch
                    ? () {
                        showSchemeMatchWhySheet(
                          context,
                          schemeName: (scheme['name'] as String?) ?? 'Scheme',
                          result: matchResult,
                        );
                      }
                    : null,
              ),
            );
          }, childCount: matchedSchemes.length),
        ),
      ),
    );

    return slivers;
  }

  Widget _buildVoiceBox() {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openAIBotSheet(context),
        borderRadius: BorderRadius.circular(30),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: const Color(0xFFE5EAF2)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.06),
                blurRadius: 28,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, color: Color(0xFF64748B)),
              const SizedBox(width: 12),
              const Expanded(
                child: Text(
                  'Ask AI or search schemes in your language...',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              InkWell(
                onTap: () => _openAIBotSheet(context),
                borderRadius: BorderRadius.circular(999),
                child: Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: _primaryColor,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: [
                      BoxShadow(
                        color: _primaryColor.withValues(alpha: 0.24),
                        blurRadius: 16,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.mic_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openAIBotSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => const AIBotSheet(),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w800,
        color: Color(0xFF0F172A),
      ),
    );
  }

  Color _matchBadgeColor(SchemeMatchResult result) {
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

  String? _schemePortalUrl(Map<String, dynamic> scheme) {
    final String? directUrl = _firstNonEmptyString(scheme, <String>[
      'applicationUrl',
      'applyUrl',
      'officialUrl',
      'websiteUrl',
      'portalUrl',
    ]);

    if (directUrl != null) {
      return directUrl;
    }

    final String name = (scheme['name'] as String?)?.toLowerCase() ?? '';
    if (name.contains('pm kisan')) {
      return 'https://pmkisan.gov.in/';
    }
    if (name.contains('ayushman bharat')) {
      return 'https://beneficiary.nha.gov.in/';
    }
    if (name.contains('pmay') || name.contains('awas')) {
      return 'https://pmaymis.gov.in/';
    }

    return null;
  }

  String? _firstNonEmptyString(Map<String, dynamic> source, List<String> keys) {
    for (final String key in keys) {
      final String value = source[key]?.toString().trim() ?? '';
      if (value.isNotEmpty) {
        return value;
      }
    }

    return null;
  }

  Future<void> _openOfficialSchemePortal(Map<String, dynamic> scheme) async {
    final String? url = _schemePortalUrl(scheme);
    if (url == null || url.trim().isEmpty) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Official application link is not available yet.'),
        ),
      );
      return;
    }

    final bool launched = await launchUrl(
      Uri.parse(url),
      mode: LaunchMode.externalApplication,
    );

    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to open the official portal.')),
      );
    }
  }

  final List<_SchemeCategory> _categories = const [
    _SchemeCategory(
      titles: {
        'en': 'Health',
        'hi': 'स्वास्थ्य',
        'mr': 'आरोग्य',
        'bn': 'স্বাস্থ্য',
        'te': 'ఆరోగ్యం',
        'ta': 'சுகாதாரம்',
        'gu': 'આરોગ્ય',
        'kn': 'ಆರೋಗ್ಯ',
        'ml': 'ആരോഗ്യം',
        'or': 'ସ୍ୱାସ୍ଥ୍ୟ',
        'pa': 'ਸਿਹਤ',
        'as': 'স্বাস্থ্য',
        'ur': 'صحت',
      },
      icon: Icons.local_hospital_rounded,
      imageUrl:
          'https://images.unsplash.com/photo-1576091160550-2173dba999ef?auto=format&fit=crop&w=1200&q=80',
    ),
    _SchemeCategory(
      titles: {
        'en': 'Agriculture',
        'hi': 'कृषि',
        'mr': 'कृषी',
        'bn': 'কৃষি',
        'te': 'వ్యవసాయం',
        'ta': 'விவசாயம்',
        'gu': 'કૃષિ',
        'kn': 'ಕೃಷಿ',
        'ml': 'കൃഷി',
        'or': 'କୃଷି',
        'pa': 'ਖੇਤੀਬਾੜੀ',
        'as': 'কৃষি',
        'ur': 'زراعت',
      },
      icon: Icons.agriculture_rounded,
      imageUrl:
          'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=1200&q=80',
    ),
    _SchemeCategory(
      titles: {
        'en': 'Housing',
        'hi': 'आवास',
        'mr': 'गृहनिर्माण',
        'bn': 'আবাসন',
        'te': 'గృహ',
        'ta': 'வீட்டுவசதி',
        'gu': 'આવાસ',
        'kn': 'ವಸತಿ',
        'ml': 'പാർപ്പിടം',
        'or': 'ଗୃହ',
        'pa': 'ਰਿਹਾਇਸ਼',
        'as': 'আৱাস',
        'ur': 'ہاؤسنگ',
      },
      icon: Icons.house_rounded,
      imageUrl:
          'https://images.unsplash.com/photo-1560518883-ce09059eeffa?auto=format&fit=crop&w=1200&q=80',
    ),
    _SchemeCategory(
      titles: {
        'en': 'Education',
        'hi': 'शिक्षा',
        'mr': 'शिक्षण',
        'bn': 'শিক্ষা',
        'te': 'విద్య',
        'ta': 'கல்வி',
        'gu': 'શિક્ષણ',
        'kn': 'ಶಿಕ್ಷಣ',
        'ml': 'വിദ്യാഭ്യാസം',
        'or': 'ଶିକ୍ଷା',
        'pa': 'ਸਿੱਖਿਆ',
        'as': 'শিক্ষা',
        'ur': 'تعلیم',
      },
      icon: Icons.school_rounded,
      imageUrl:
          'https://images.unsplash.com/photo-1523050854058-8df90110c9f1?q=80&w=800&auto=format&fit=crop',
    ),
  ];

  final List<_DiscoveryCategoryFilter> _discoveryFilters = const [
    _DiscoveryCategoryFilter(label: 'All', keywords: <String>[]),
    _DiscoveryCategoryFilter(
      label: '🚜 Farming',
      keywords: <String>['agriculture', 'farming', 'farmer', 'kisan', 'crop'],
    ),
    _DiscoveryCategoryFilter(
      label: '📚 Education',
      keywords: <String>['education', 'school', 'college', 'scholarship'],
    ),
    _DiscoveryCategoryFilter(
      label: '🏥 Health',
      keywords: <String>['health', 'medical', 'hospital', 'ayushman'],
    ),
    _DiscoveryCategoryFilter(
      label: '👩 Women',
      keywords: <String>[
        'women',
        'woman',
        'female',
        'girl',
        'mahila',
        'self help',
        'maternity',
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _profileFuture = StorageService().getProfile();
    _recommendationFuture = _loadRecommendations();
    _initializeSearchSpeech();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _speechToText.stop();
    super.dispose();
  }

  Future<_RecommendationResult> _loadRecommendations() async {
    final Map<String, dynamic>? profile = await _profileFuture;

    if (profile == null) {
      return const _RecommendationResult(
        userProfile: null,
        matchedSchemes: <Map<String, dynamic>>[],
      );
    }

    final List<Map<String, dynamic>> allSchemes = await SchemeApiService()
        .fetchSchemes(profile);
    final List<Map<String, dynamic>> matchedSchemes = getMatchedSchemes(
      allSchemes,
      profile,
    );

    return _RecommendationResult(
      userProfile: profile,
      matchedSchemes: matchedSchemes,
    );
  }

  Future<void> _initializeSearchSpeech() async {
    final bool available = await _speechToText.initialize(
      onStatus: (status) {
        if (status == 'done' && mounted) {
          setState(() {
            _isListeningForSearch = false;
          });
        }
      },
      onError: (_) {
        if (mounted) {
          setState(() {
            _isListeningForSearch = false;
          });
        }
      },
    );

    if (!mounted) {
      return;
    }

    setState(() {
      _speechAvailable = available;
    });
  }

  String _currentLocale() {
    final _LanguageOption language = _languages.firstWhere(
      (_LanguageOption option) => option.code == _currentLanguageCode,
      orElse: () => _languages.first,
    );
    return language.locale;
  }

  Future<void> _toggleVoiceSearch() async {
    if (!_speechAvailable) {
      await _initializeSearchSpeech();
    }

    if (!_speechAvailable) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Voice search is not available on this device.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_isListeningForSearch) {
      await _speechToText.stop();
      if (!mounted) {
        return;
      }

      setState(() {
        _isListeningForSearch = false;
      });
      return;
    }

    setState(() {
      _isListeningForSearch = true;
    });

    await _speechToText.listen(
      listenMode: stt.ListenMode.confirmation,
      localeId: _currentLocale(),
      partialResults: true,
      onResult: (result) {
        if (!mounted) {
          return;
        }

        setState(() {
          _searchController.text = result.recognizedWords;
          _searchController.selection = TextSelection.fromPosition(
            TextPosition(offset: _searchController.text.length),
          );
          _searchQuery = result.recognizedWords;
        });
      },
    );
  }

  Future<void> _speak(String text) async {
    await TtsService().speak(text);
  }

  String _localizedTitle(_SchemeCategory category) {
    return category.titles[_currentLanguageCode] ?? category.titles['en'] ?? '';
  }

  String _schemeSearchText(Map<String, dynamic> scheme) {
    final String name = (scheme['name'] as String?) ?? '';
    final String description = (scheme['description'] as String?) ?? '';
    final String category = (scheme['category'] as String?) ?? '';
    final String benefit = (scheme['benefit'] as String?) ?? '';
    final String deadline = (scheme['deadline'] as String?) ?? '';

    return <String>[
      name,
      description,
      category,
      benefit,
      deadline,
    ].where((String value) => value.trim().isNotEmpty).join(' ').toLowerCase();
  }

  String _schemeId(Map<String, dynamic> scheme) {
    final String existingId = scheme['id']?.toString().trim() ?? '';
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

  bool _matchesDiscoveryCategory(Map<String, dynamic> scheme) {
    final _DiscoveryCategoryFilter filter = _discoveryFilters.firstWhere(
      (_DiscoveryCategoryFilter item) =>
          item.label == _selectedDiscoveryCategory,
      orElse: () => _discoveryFilters.first,
    );

    if (filter.keywords.isEmpty) {
      return true;
    }

    final String searchableText = _schemeSearchText(scheme);
    return filter.keywords.any(searchableText.contains);
  }

  DateTime? _parseDeadline(String value) {
    final String normalized = value.trim();
    if (normalized.isEmpty) {
      return null;
    }

    final DateTime? isoParsed = DateTime.tryParse(normalized);
    if (isoParsed != null) {
      return isoParsed;
    }

    final RegExp numericPattern = RegExp(
      r'^(\d{1,2})[\/\-](\d{1,2})[\/\-](\d{4})$',
    );
    final Match? numericMatch = numericPattern.firstMatch(normalized);
    if (numericMatch != null) {
      final int day = int.parse(numericMatch.group(1)!);
      final int month = int.parse(numericMatch.group(2)!);
      final int year = int.parse(numericMatch.group(3)!);
      return DateTime(year, month, day);
    }

    final RegExp alphaPattern = RegExp(
      r'^(\d{1,2})\s+([A-Za-z]{3,9})\s+(\d{4})$',
    );
    final Match? alphaMatch = alphaPattern.firstMatch(normalized);
    if (alphaMatch != null) {
      final int day = int.parse(alphaMatch.group(1)!);
      final String monthName = alphaMatch.group(2)!.toLowerCase();
      final int year = int.parse(alphaMatch.group(3)!);
      const Map<String, int> monthLookup = <String, int>{
        'jan': 1,
        'january': 1,
        'feb': 2,
        'february': 2,
        'mar': 3,
        'march': 3,
        'apr': 4,
        'april': 4,
        'may': 5,
        'jun': 6,
        'june': 6,
        'jul': 7,
        'july': 7,
        'aug': 8,
        'august': 8,
        'sep': 9,
        'september': 9,
        'oct': 10,
        'october': 10,
        'nov': 11,
        'november': 11,
        'dec': 12,
        'december': 12,
      };
      final int? month = monthLookup[monthName];
      if (month != null) {
        return DateTime(year, month, day);
      }
    }

    return null;
  }

  DateTime? _schemeDeadline(Map<String, dynamic> scheme) {
    for (final String key in <String>[
      'deadline',
      'lastDate',
      'closingDate',
      'applyBy',
    ]) {
      final dynamic rawValue = scheme[key];
      if (rawValue is String) {
        final DateTime? parsed = _parseDeadline(rawValue);
        if (parsed != null) {
          return parsed;
        }
      }
    }

    return null;
  }

  int _compareByDeadline(
    Map<String, dynamic> left,
    Map<String, dynamic> right,
  ) {
    final DateTime? leftDeadline = _schemeDeadline(left);
    final DateTime? rightDeadline = _schemeDeadline(right);

    if (leftDeadline == null && rightDeadline == null) {
      return _schemeSearchText(left).compareTo(_schemeSearchText(right));
    }

    if (leftDeadline == null) {
      return 1;
    }

    if (rightDeadline == null) {
      return -1;
    }

    final int result = leftDeadline.compareTo(rightDeadline);
    if (result != 0) {
      return result;
    }

    return _schemeSearchText(left).compareTo(_schemeSearchText(right));
  }

  List<Map<String, dynamic>> getMatchedSchemes(
    List<Map<String, dynamic>> allSchemes,
    Map<String, dynamic> userProfile,
  ) {
    final String userCategory = _normalizeCategoryLabel(
      userProfile['category'],
    );
    final double? userIncome = _parseIncomeValue(userProfile['income']);

    if (userCategory.isEmpty || userIncome == null) {
      return <Map<String, dynamic>>[];
    }

    return allSchemes.where((Map<String, dynamic> scheme) {
      final double? incomeLimit = _schemeIncomeLimit(scheme);
      if (incomeLimit != null && userIncome > incomeLimit) {
        return false;
      }

      final Set<String> eligibleCategories = _schemeEligibleCategories(scheme);
      if (eligibleCategories.isEmpty) {
        return true;
      }

      return _categoryMatches(userCategory, eligibleCategories);
    }).toList();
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

  double? _schemeIncomeLimit(Map<String, dynamic> scheme) {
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
      final double? parsedValue = _parseIncomeValue(scheme[key]);
      if (parsedValue != null) {
        return parsedValue;
      }
    }

    return null;
  }

  Set<String> _schemeEligibleCategories(Map<String, dynamic> scheme) {
    final Set<String> categories = <String>{};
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
      if (rawValue is Iterable) {
        for (final dynamic item in rawValue) {
          final String normalized = _normalizeCategoryLabel(item);
          if (normalized.isNotEmpty) {
            categories.add(normalized);
          }
        }
        continue;
      }

      if (rawValue is String) {
        for (final String part in rawValue.split(RegExp(r'[,/|]|\band\b'))) {
          final String normalized = _normalizeCategoryLabel(part);
          if (normalized.isNotEmpty) {
            categories.add(normalized);
          }
        }
      }
    }

    return categories;
  }

  bool _categoryMatches(String userCategory, Set<String> eligibleCategories) {
    for (final String category in eligibleCategories) {
      if (category == 'all' ||
          category == 'any' ||
          category == 'everyone' ||
          category == 'general') {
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

  String _normalizeCategoryLabel(dynamic value) {
    final String normalized = value?.toString().trim().toLowerCase() ?? '';
    if (normalized.isEmpty) {
      return '';
    }

    return normalized.replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
  }

  List<Map<String, dynamic>> _filterSchemes(
    List<Map<String, dynamic>> schemes,
  ) {
    final String query = _searchQuery.trim().toLowerCase();

    final List<Map<String, dynamic>> filteredSchemes = schemes.where((scheme) {
      final String searchableText = _schemeSearchText(scheme);
      final bool matchesQuery = query.isEmpty || searchableText.contains(query);
      final bool matchesCategory = _matchesDiscoveryCategory(scheme);
      return matchesQuery && matchesCategory;
    }).toList();

    if (_sortByDeadline) {
      filteredSchemes.sort(_compareByDeadline);
    }

    return filteredSchemes;
  }

  Future<void> _selectLanguage(String code, String locale) async {
    if (!mounted) {
      return;
    }

    await context.read<AppLanguageProvider>().setLanguage(code);
  }

  String get _currentLanguageCode {
    return context.read<AppLanguageProvider>().languageCode;
  }

  void _showLanguagePicker() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Select Language',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  children: _languages
                      .map(
                        (language) => _LanguageTile(
                          label: language.label,
                          code: language.code,
                          selectedCode: _currentLanguageCode,
                          onTap: () async {
                            Navigator.pop(sheetContext);
                            await _selectLanguage(
                              language.code,
                              language.locale,
                            );
                          },
                        ),
                      )
                      .toList(),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildEmbeddedLanguageButton() {
    final bool isHindi = _currentLanguageCode == 'hi';

    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: _showLanguagePicker,
        icon: const Icon(Icons.language, size: 16),
        label: Text(isHindi ? 'हिंदी' : 'EN'),
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          backgroundColor: Colors.blue.withOpacity(0.1),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
          });
        },
        decoration: InputDecoration(
          hintText: 'Search schemes, benefits, or categories...',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: IconButton(
            onPressed: _toggleVoiceSearch,
            tooltip: 'Voice search',
            icon: Icon(
              _isListeningForSearch
                  ? Icons.mic_rounded
                  : Icons.mic_none_rounded,
              color: _isListeningForSearch
                  ? const Color(0xFFB91C1C)
                  : _primaryColor,
            ),
          ),
          filled: true,
          fillColor: const Color(0xFFF8FAFC),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(18),
            borderSide: BorderSide(color: Colors.grey.shade200),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(18)),
            borderSide: BorderSide(color: _primaryColor, width: 1.2),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryChips() {
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _discoveryFilters.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (context, index) {
          final _DiscoveryCategoryFilter filter = _discoveryFilters[index];
          final bool isSelected = _selectedDiscoveryCategory == filter.label;

          return FilterChip(
            label: Text(filter.label),
            selected: isSelected,
            onSelected: (_) {
              setState(() {
                _selectedDiscoveryCategory = filter.label;
              });
            },
            showCheckmark: false,
            labelStyle: TextStyle(
              color: isSelected ? _primaryColor : const Color(0xFF0F172A),
              fontWeight: FontWeight.w700,
            ),
            backgroundColor: Colors.white,
            selectedColor: const Color(0xFFF0F7F2),
            side: BorderSide(
              color: isSelected ? _primaryColor : const Color(0xFFE5EAF2),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(999),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSortButton() {
    return Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: () {
          setState(() {
            _sortByDeadline = !_sortByDeadline;
          });
        },
        icon: Icon(
          _sortByDeadline ? Icons.schedule_rounded : Icons.sort_rounded,
          size: 18,
        ),
        label: Text(
          _sortByDeadline ? 'Sorted by Deadline' : 'Sort by Deadline',
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: _primaryColor,
          side: const BorderSide(color: _primaryColor),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildDiscoveryEngineSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Discovery Engine',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Color(0xFF0F172A),
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Search, filter, and sort schemes that match your needs.',
          style: TextStyle(fontSize: 13, color: Color(0xFF64748B), height: 1.4),
        ),
        const SizedBox(height: 14),
        _buildSearchBar(),
        const SizedBox(height: 14),
        _buildCategoryChips(),
        const SizedBox(height: 12),
        _buildSortButton(),
        const SizedBox(height: 14),
        FutureBuilder<_RecommendationResult>(
          future: _recommendationFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                height: 180,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: _primaryColor,
                    strokeWidth: 2.6,
                  ),
                ),
              );
            }

            if (!snapshot.hasData) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: const Text(
                  'Unable to load discovery results right now.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }

            final List<Map<String, dynamic>> matchedSchemes = _filterSchemes(
              snapshot.data!.matchedSchemes,
            );

            if (matchedSchemes.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => const ProfileScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Complete your profile to see matches',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }

            return ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: matchedSchemes.length,
              itemBuilder: (context, index) {
                final Map<String, dynamic> scheme = matchedSchemes[index];
                final String schemeId = _schemeId(scheme);
                final SchemeMatchResult matchResult = compareProfileToScheme(
                  profile: snapshot.data!.userProfile,
                  scheme: scheme,
                );
                final String name = (scheme['name'] as String?) ?? 'Scheme';
                final String description =
                    (scheme['description'] as String?) ??
                    'No description available.';
                final String category =
                    (scheme['category'] as String?) ?? 'General';
                final String? deadline = (scheme['deadline'] as String?);

                return _DiscoverySchemeCard(
                  schemeId: schemeId,
                  matchResult: matchResult,
                  name: name,
                  description: description,
                  category: category,
                  deadline: deadline,
                  onTap: () async {
                    await showSchemeDetailSheet(
                      context,
                      scheme: scheme,
                      matchResult: matchResult,
                    );
                  },
                  onWhyPressed: matchResult.isLowMatch
                      ? () {
                          showSchemeMatchWhySheet(
                            context,
                            schemeName: name,
                            result: matchResult,
                          );
                        }
                      : null,
                  onSpeak: () async {
                    await _speak(name);
                  },
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildPageContent() {
    return Consumer<NewsUpdatesProvider>(
      builder: (context, newsUpdatesProvider, child) {
        return SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.embeddedInDashboard) ...[
                  _buildEmbeddedLanguageButton(),
                  const SizedBox(height: 14),
                ],
                _buildLatestUpdatesSection(newsUpdatesProvider),
                const SizedBox(height: 20),
                _buildDiscoveryEngineSection(),
                const SizedBox(height: 20),
                _buildIntroCard(),
                const SizedBox(height: 16),
                _buildRecommendedSection(),
                const SizedBox(height: 20),
                GridView.builder(
                  itemCount: _categories.length,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.88,
                  ),
                  itemBuilder: (context, index) {
                    final _SchemeCategory category = _categories[index];
                    return _SchemeCategoryCard(
                      category: category,
                      title: _localizedTitle(category),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => CategorySchemesScreen(
                              categoryName: _localizedTitle(category),
                              currentLangCode: _currentLanguageCode,
                              categoryIcon: category.icon,
                            ),
                          ),
                        );
                      },
                      onSpeak: () async {
                        await _speak(_localizedTitle(category));
                      },
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLatestUpdatesSection(NewsUpdatesProvider newsUpdatesProvider) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Latest Updates',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (context) => const NotificationScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.notifications_none_rounded, size: 18),
              label: Text(
                newsUpdatesProvider.hasUnreadUpdates
                    ? '${newsUpdatesProvider.unreadCount} new'
                    : 'All read',
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF156B3B),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (!newsUpdatesProvider.isLoaded)
          Container(
            height: 220,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Center(
              child: CircularProgressIndicator(color: _primaryColor),
            ),
          )
        else if (newsUpdatesProvider.updates.isEmpty)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: const Text(
              'No updates available right now.',
              style: TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        else
          SizedBox(
            height: 240,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: newsUpdatesProvider.updates.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final NewsUpdate update = newsUpdatesProvider.updates[index];
                final bool isUnread = newsUpdatesProvider.isUnread(update.id);

                return _LatestUpdateCard(
                  update: update,
                  isUnread: isUnread,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => const NotificationScreen(),
                      ),
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildIntroCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 52,
            width: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7F2),
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.verified_user_rounded,
              color: _primaryColor,
            ),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Text(
              'Explore curated government schemes with a premium, voice-friendly experience.',
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: Color(0xFF64748B),
              ),
            ),
          ),
          IconButton(
            onPressed: () => _speak('Explore curated government schemes'),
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

  Widget _buildRecommendedSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Recommended Schemes',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF0F172A),
                ),
              ),
            ),
            _VoiceDotButton(
              onPressed: () async {
                await _speak('Recommended Schemes');
              },
            ),
          ],
        ),
        const SizedBox(height: 14),
        FutureBuilder<_RecommendationResult>(
          future: _recommendationFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return Container(
                height: 198,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Center(
                  child: CircularProgressIndicator(
                    color: _primaryColor,
                    strokeWidth: 2.6,
                  ),
                ),
              );
            }

            if (snapshot.hasError) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Text(
                  'Unable to load recommendations right now.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }

            final _RecommendationResult? result = snapshot.data;

            if (result == null) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: const Text(
                  'Unable to load recommendations right now.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              );
            }

            final List<Map<String, dynamic>> matchedSchemes = _filterSchemes(
              result.matchedSchemes,
            );

            if (matchedSchemes.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 18,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Center(
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (context) => const ProfileScreen(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _primaryColor,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 14,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Complete your profile to see matches',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              );
            }

            return SizedBox(
              height: 198,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: matchedSchemes.length,
                itemBuilder: (context, index) {
                  final Map<String, dynamic> scheme = matchedSchemes[index];
                  final String schemeId = _schemeId(scheme);
                  final SchemeMatchResult matchResult = compareProfileToScheme(
                    profile: result.userProfile,
                    scheme: scheme,
                  );
                  final String schemeName =
                      (scheme['name'] as String?) ?? 'Scheme';
                  final String schemeDescription =
                      (scheme['description'] as String?) ??
                      'No description available.';

                  return _RecommendedSchemeCard(
                    schemeId: schemeId,
                    matchResult: matchResult,
                    name: schemeName,
                    description: schemeDescription,
                    onTap: () async {
                      await showSchemeDetailSheet(
                        context,
                        scheme: scheme,
                        matchResult: matchResult,
                      );
                    },
                    onWhyPressed: matchResult.isLowMatch
                        ? () {
                            showSchemeMatchWhySheet(
                              context,
                              schemeName: schemeName,
                              result: matchResult,
                            );
                          }
                        : null,
                    onSpeak: () async {
                      await _speak(schemeName);
                    },
                  );
                },
              ),
            );
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embeddedInDashboard) {
      return Container(color: _backgroundColor, child: _buildPageContent());
    }

    return Scaffold(
      backgroundColor: _backgroundColor,
      body: _buildPageContent(),
    );
  }
}

String? _firstNonEmptyString(Map<String, dynamic> source, List<String> keys) {
  for (final String key in keys) {
    final String value = source[key]?.toString().trim() ?? '';
    if (value.isNotEmpty) {
      return value;
    }
  }

  return null;
}

class _SchemeCategory {
  const _SchemeCategory({
    required this.titles,
    required this.icon,
    required this.imageUrl,
  });

  final Map<String, String> titles;
  final IconData icon;
  final String imageUrl;
}

class _LanguageOption {
  const _LanguageOption({
    required this.label,
    required this.code,
    required this.locale,
  });

  final String label;
  final String code;
  final String locale;
}

class _LanguageTile extends StatelessWidget {
  const _LanguageTile({
    required this.label,
    required this.code,
    required this.selectedCode,
    required this.onTap,
  });

  final String label;
  final String code;
  final String selectedCode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isSelected = selectedCode == code;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Material(
        color: isSelected ? const Color(0xFFF0F7F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(18),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 6,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          leading: CircleAvatar(
            backgroundColor: const Color(0xFF156B3B).withValues(alpha: 0.12),
            child: const Icon(
              Icons.translate_rounded,
              color: Color(0xFF156B3B),
            ),
          ),
          title: Text(
            label,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          subtitle: Text(
            code.toUpperCase(),
            style: const TextStyle(color: Color(0xFF64748B)),
          ),
          trailing: isSelected
              ? const Icon(Icons.check_circle, color: Color(0xFF156B3B))
              : const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF94A3B8),
                ),
        ),
      ),
    );
  }
}

class _RecommendationResult {
  const _RecommendationResult({
    required this.userProfile,
    required this.matchedSchemes,
  });

  final Map<String, dynamic>? userProfile;
  final List<Map<String, dynamic>> matchedSchemes;
}

class _DiscoveryCategoryFilter {
  const _DiscoveryCategoryFilter({required this.label, required this.keywords});

  final String label;
  final List<String> keywords;
}

class _DiscoverySchemeCard extends StatelessWidget {
  const _DiscoverySchemeCard({
    required this.schemeId,
    required this.matchResult,
    required this.name,
    required this.description,
    required this.category,
    required this.deadline,
    required this.onTap,
    required this.onWhyPressed,
    required this.onSpeak,
  });

  final String schemeId;
  final SchemeMatchResult matchResult;
  final String name;
  final String description;
  final String category;
  final String? deadline;
  final Future<void> Function() onTap;
  final VoidCallback? onWhyPressed;
  final Future<void> Function() onSpeak;

  @override
  Widget build(BuildContext context) {
    final SavedSchemesProvider savedSchemesProvider = context
        .watch<SavedSchemesProvider>();
    final bool isSaved = savedSchemesProvider.isSaved(schemeId);
    final bool hasDeadline = deadline != null && deadline!.trim().isNotEmpty;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          onTap();
        },
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.grey.shade200),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 52),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          height: 48,
                          width: 48,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF0F7F2),
                            borderRadius: BorderRadius.all(Radius.circular(16)),
                          ),
                          child: const Icon(
                            Icons.workspace_premium_rounded,
                            color: _HomeScreenState._primaryColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Flexible(
                                child: Text(
                                  category,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF64748B),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SchemeMatchSummary(
                        result: matchResult,
                        onWhyPressed: onWhyPressed,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (hasDeadline)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEFF6FF),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Deadline: $deadline',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF1D4ED8),
                                ),
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'Deadline not listed',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: _SchemeCardActions(
                  isSaved: isSaved,
                  onBookmarkToggle: () async {
                    await context.read<SavedSchemesProvider>().toggleScheme(
                      schemeId,
                    );
                  },
                  onSpeak: onSpeak,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SchemeCategoryCard extends StatelessWidget {
  const _SchemeCategoryCard({
    required this.category,
    required this.title,
    required this.onTap,
    required this.onSpeak,
  });

  final _SchemeCategory category;
  final String title;
  final VoidCallback onTap;
  final Future<void> Function() onSpeak;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 0.92,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.12),
                  blurRadius: 24,
                  offset: const Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(color: const Color(0xFFBAE6FD)),
                  Positioned.fill(
                    child: SizedBox.expand(
                      child: Image.network(
                        category.imageUrl,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return Container(
                            color: const Color(0xFFE0F2FE),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.school,
                              size: 40,
                              color: Colors.blue,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0x880F172A),
                          Color(0x220F172A),
                          Color(0xCC0F172A),
                        ],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    category.icon,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    'Explore',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            _VoiceDotButton(onPressed: onSpeak),
                          ],
                        ),
                        const Spacer(),
                        Text(
                          title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.05,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Tap to view schemes',
                          style: TextStyle(
                            color: Color(0xFFE0F2FE),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecommendedSchemeCard extends StatelessWidget {
  const _RecommendedSchemeCard({
    required this.schemeId,
    required this.matchResult,
    required this.name,
    required this.description,
    required this.onTap,
    required this.onWhyPressed,
    required this.onSpeak,
  });

  final String schemeId;
  final SchemeMatchResult matchResult;
  final String name;
  final String description;
  final Future<void> Function() onTap;
  final VoidCallback? onWhyPressed;
  final Future<void> Function() onSpeak;

  @override
  Widget build(BuildContext context) {
    final SavedSchemesProvider savedSchemesProvider = context
        .watch<SavedSchemesProvider>();
    final bool isSaved = savedSchemesProvider.isSaved(schemeId);

    return SizedBox(
      width: 286,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            onTap();
          },
          borderRadius: BorderRadius.circular(22),
          child: Card(
            elevation: 0,
            color: Colors.white,
            shadowColor: Colors.black.withOpacity(0.04),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: BorderSide(color: Colors.grey.shade200),
            ),
            child: SizedBox(
              height: 244,
              child: Stack(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          height: 56,
                          width: 56,
                          decoration: const BoxDecoration(
                            color: Color(0xFFF0F7F2),
                            borderRadius: BorderRadius.all(Radius.circular(18)),
                          ),
                          child: const Icon(
                            Icons.receipt_long_rounded,
                            color: _HomeScreenState._primaryColor,
                            size: 30,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: SchemeMatchSummary(
                            result: matchResult,
                            onWhyPressed: onWhyPressed,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Expanded(
                          child: Text(
                            description,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.blueGrey.shade600,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    top: 10,
                    right: 10,
                    child: _SchemeCardActions(
                      isSaved: isSaved,
                      onBookmarkToggle: () async {
                        await context.read<SavedSchemesProvider>().toggleScheme(
                          schemeId,
                        );
                      },
                      onSpeak: onSpeak,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LatestUpdateCard extends StatelessWidget {
  const _LatestUpdateCard({
    required this.update,
    required this.isUnread,
    required this.onTap,
  });

  final NewsUpdate update;
  final bool isUnread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 270,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.grey.shade200),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      height: 46,
                      width: 46,
                      decoration: BoxDecoration(
                        color: update.accentColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(update.icon, color: update.accentColor),
                    ),
                    const Spacer(),
                    if (isUnread)
                      Container(
                        width: 10,
                        height: 10,
                        decoration: const BoxDecoration(
                          color: Color(0xFFDC2626),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  update.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  update.summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        update.category,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        update.publishedLabel,
                        textAlign: TextAlign.right,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF94A3B8),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PremiumSchemeCard extends StatelessWidget {
  const _PremiumSchemeCard({
    required this.schemeId,
    required this.scheme,
    required this.matchResult,
    required this.onWhyPressed,
  });

  final String schemeId;
  final Map<String, dynamic> scheme;
  final SchemeMatchResult matchResult;
  final VoidCallback? onWhyPressed;

  @override
  Widget build(BuildContext context) {
    final SavedSchemesProvider savedSchemesProvider = context
        .watch<SavedSchemesProvider>();
    final bool isSaved = savedSchemesProvider.isSaved(schemeId);
    final String name = (scheme['name'] as String?) ?? 'Scheme';
    final String description =
        (scheme['description'] as String?) ?? 'No description available.';
    final String category = (scheme['category'] as String?) ?? 'General';
    final String? deadline = scheme['deadline'] as String?;
    final bool hasDeadline = deadline != null && deadline.trim().isNotEmpty;
    final Color badgeColor = _schemeMatchColor(matchResult);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          showSchemeDetailSheet(
            context,
            scheme: scheme,
            matchResult: matchResult,
          );
        },
        borderRadius: BorderRadius.circular(24),
        child: Card(
          elevation: 2,
          shadowColor: Colors.black.withValues(alpha: 0.08),
          color: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      height: 54,
                      width: 54,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0F7F2),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: _HomeScreenState._primaryColor,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                              height: 1.2,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            category,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: badgeColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                matchResult.badgeLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: badgeColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              onPressed: () async {
                                await savedSchemesProvider.toggleScheme(
                                  schemeId,
                                );
                              },
                              tooltip: isSaved ? 'Unsave' : 'Save',
                              style: IconButton.styleFrom(
                                backgroundColor: isSaved
                                    ? const Color(0xFFDCFCE7)
                                    : const Color(0xFFF8FAFC),
                                foregroundColor: isSaved
                                    ? const Color(0xFF15803D)
                                    : const Color(0xFF64748B),
                                shape: const CircleBorder(),
                              ),
                              icon: Icon(
                                isSaved
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                              ),
                            ),
                          ],
                        ),
                        if (matchResult.isLowMatch && onWhyPressed != null)
                          TextButton(
                            onPressed: onWhyPressed,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              foregroundColor: const Color(0xFFB91C1C),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                            ),
                            child: const Text(
                              'Why?',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  description,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.45,
                    color: Color(0xFF475569),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    if (hasDeadline)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEFF6FF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Deadline: $deadline',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1D4ED8),
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Deadline not listed',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      await _openOfficialSchemePortal(context, scheme);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _HomeScreenState._primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Apply Now',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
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

class _LoadingSchemeCard extends StatelessWidget {
  const _LoadingSchemeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: const Center(
        child: CircularProgressIndicator(color: _HomeScreenState._primaryColor),
      ),
    );
  }
}

class _EmptySchemeState extends StatelessWidget {
  const _EmptySchemeState({
    required this.message,
    this.onActionPressed,
    this.actionLabel,
  });

  final String message;
  final VoidCallback? onActionPressed;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        children: [
          Container(
            height: 72,
            width: 72,
            decoration: BoxDecoration(
              color: const Color(0xFFF0F7F2),
              borderRadius: BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.widgets_rounded,
              color: _HomeScreenState._primaryColor,
              size: 34,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: Color(0xFF475569),
              fontWeight: FontWeight.w600,
            ),
          ),
          if (onActionPressed != null && actionLabel != null) ...[
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: onActionPressed,
              style: ElevatedButton.styleFrom(
                backgroundColor: _HomeScreenState._primaryColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

class _SchemeCardActions extends StatelessWidget {
  const _SchemeCardActions({
    required this.isSaved,
    required this.onBookmarkToggle,
    required this.onSpeak,
  });

  final bool isSaved;
  final Future<void> Function() onBookmarkToggle;
  final Future<void> Function() onSpeak;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _BookmarkButton(isSaved: isSaved, onPressed: onBookmarkToggle),
        const SizedBox(height: 8),
        _VoiceDotButton(onPressed: onSpeak),
      ],
    );
  }
}

class _BookmarkButton extends StatelessWidget {
  const _BookmarkButton({required this.isSaved, required this.onPressed});

  final bool isSaved;
  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isSaved ? const Color(0xFFDCFCE7) : Colors.white,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          onPressed();
        },
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: isSaved ? const Color(0xFF86EFAC) : Colors.grey.shade200,
            ),
          ),
          child: Icon(
            Icons.bookmark_rounded,
            size: 18,
            color: isSaved ? const Color(0xFF15803D) : const Color(0xFF94A3B8),
          ),
        ),
      ),
    );
  }
}

class _VoiceDotButton extends StatelessWidget {
  const _VoiceDotButton({required this.onPressed});

  final Future<void> Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.orange.shade50,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          onPressed();
        },
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.orange.shade100),
          ),
          child: Icon(
            Icons.volume_up_rounded,
            size: 18,
            color: Colors.orange.shade800,
          ),
        ),
      ),
    );
  }
}

Future<void> _openOfficialSchemePortal(
  BuildContext context,
  Map<String, dynamic> scheme,
) async {
  final String? url = _resolveOfficialSchemePortalUrl(scheme);
  if (url == null || url.trim().isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Official application link is not available yet.'),
      ),
    );
    return;
  }

  final bool launched = await launchUrl(
    Uri.parse(url),
    mode: LaunchMode.externalApplication,
  );

  if (!launched && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open the official portal.')),
    );
  }
}

String? _resolveOfficialSchemePortalUrl(Map<String, dynamic> scheme) {
  final String? directUrl = _firstNonEmptyString(scheme, <String>[
    'applicationUrl',
    'applyUrl',
    'officialUrl',
    'websiteUrl',
    'portalUrl',
  ]);

  if (directUrl != null) {
    return directUrl;
  }

  final String name = (scheme['name'] as String?)?.toLowerCase() ?? '';
  if (name.contains('pm kisan')) {
    return 'https://pmkisan.gov.in/';
  }
  if (name.contains('ayushman bharat')) {
    return 'https://beneficiary.nha.gov.in/';
  }
  if (name.contains('pmay') || name.contains('awas')) {
    return 'https://pmaymis.gov.in/';
  }

  return null;
}

Color _schemeMatchColor(SchemeMatchResult result) {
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
