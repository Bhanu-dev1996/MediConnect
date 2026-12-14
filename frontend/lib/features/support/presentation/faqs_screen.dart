import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/help_centre_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FaqStrings {
  const _FaqStrings({
    required this.appBarTitle,
    required this.heroEyebrow,
    required this.heroTitle,
    required this.heroSubtitle,
    required this.searchHint,
    required this.allChip,
    required this.wasHelpful,
    required this.yesHelpful,
    required this.noNotHelpful,
    required this.thankYou,
    required this.offlineBanner,
    required this.didntFindTitle,
    required this.didntFindSubtitle,
    required this.contactSupport,
    required this.browseHelpCentre,
    required this.disclaimer,
  });

  final String appBarTitle;
  final String heroEyebrow;
  final String heroTitle;
  final String heroSubtitle;
  final String searchHint;
  final String allChip;
  final String wasHelpful;
  final String yesHelpful;
  final String noNotHelpful;
  final String thankYou;
  final String offlineBanner;
  final String didntFindTitle;
  final String didntFindSubtitle;
  final String contactSupport;
  final String browseHelpCentre;
  final String disclaimer;

  static _FaqStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const _FaqStrings(
        appBarTitle: 'తరచుగా అడిగే ప్రశ్నలు',
        heroEyebrow: 'త్వరిత సమాధానాలు',
        heroTitle: 'ప్రశ్నలు ఉన్నాయా? మా వద్ద సమాధానాలు ఉన్నాయి.',
        heroSubtitle:
            'హీలోరా గురించి సాధారణంగా అడిగే ప్రశ్నలకు ఉపయోగకరమైన సమాధానాలను కనుగొనండి.',
        searchHint: 'ప్రశ్నలను వెతకండి...',
        allChip: 'అన్నీ',
        wasHelpful: 'ఈ సమాధానం ఉపయోగపడిందా?',
        yesHelpful: 'అవును, ఉపయోగపడింది',
        noNotHelpful: 'లేదు',
        thankYou: 'మీ అభిప్రాయానికి ధన్యవాదాలు.',
        offlineBanner: 'మీరు ఆఫ్‌లైన్‌లో ఉన్నారు. సేవ్ చేసిన ప్రశ్నలు చూపబడుతున్నాయి.',
        didntFindTitle: 'మీ సమాధానం దొరకలేదా?',
        didntFindSubtitle: 'మరింత సహాయం కోసం సపోర్ట్ అభ్యర్థనను పంపండి.',
        contactSupport: 'సపోర్ట్‌ను సంప్రదించండి',
        browseHelpCentre: 'హెల్ప్ సెంటర్ చూడండి',
        disclaimer:
            'ఈ FAQలు యాప్ సంబంధిత సహాయం కోసం మాత్రమే, వైద్య సలహాకు ప్రత్యామ్నాయం కాదు. అత్యవసర వైద్య సేవలకు స్థానిక అత్యవసర నంబర్‌ను సంప్రదించండి.',
      );
    }
    if (lang == 'Hindi') {
      return const _FaqStrings(
        appBarTitle: 'अक्सर पूछे जाने वाले प्रश्न',
        heroEyebrow: 'त्वरित उत्तर',
        heroTitle: 'प्रश्न हैं? हमारे पास उत्तर हैं।',
        heroSubtitle:
            'हीलोरा के बारे में अक्सर पूछे जाने वाले प्रश्नों के उपयोगी उत्तर पाएं।',
        searchHint: 'प्रश्न खोजें...',
        allChip: 'सभी',
        wasHelpful: 'क्या यह उत्तर उपयोगी था?',
        yesHelpful: 'हाँ, उपयोगी था',
        noNotHelpful: 'नहीं',
        thankYou: 'आपकी प्रतिक्रिया के लिए धन्यवाद।',
        offlineBanner: 'आप ऑफ़लाइन हैं। सहेजे गए प्रश्न दिखाए जा रहे हैं।',
        didntFindTitle: 'अपना उत्तर नहीं मिला?',
        didntFindSubtitle: 'अतिरिक्त सहायता के लिए सपोर्ट अनुरोध भेजें।',
        contactSupport: 'सपोर्ट से संपर्क करें',
        browseHelpCentre: 'हेल्प सेंटर देखें',
        disclaimer:
            'ये FAQ केवल ऐप सहायता के लिए हैं और पेशेवर चिकित्सा सलाह का विकल्प नहीं हैं। आपातकालीन स्थिति में स्थानीय आपातकालीन सेवाओं से संपर्क करें।',
      );
    }
    return const _FaqStrings(
      appBarTitle: 'FAQs',
      heroEyebrow: 'QUICK ANSWERS',
      heroTitle: "Questions? We've got answers.",
      heroSubtitle:
          'Find helpful answers to commonly asked questions about Healora.',
      searchHint: 'Search frequently asked questions...',
      allChip: 'All',
      wasHelpful: 'Was this answer helpful?',
      yesHelpful: 'Yes, helpful',
      noNotHelpful: 'No, not helpful',
      thankYou: 'Thank you for your feedback.',
      offlineBanner: "You're offline. Showing available saved questions.",
      didntFindTitle: "Didn't find your answer?",
      didntFindSubtitle: 'Send us a support request for additional assistance.',
      contactSupport: 'Contact Support',
      browseHelpCentre: 'Browse Help Centre',
      disclaimer:
          'These FAQs provide application-related assistance and are not a substitute for professional medical advice. Healora support is not an emergency medical service.',
    );
  }
}

class _FaqCategoryOption {
  const _FaqCategoryOption({
    required this.id,
    required this.label,
    required this.count,
  });

  final String id;
  final String label;
  final int count;
}

/// Dedicated FAQs screen with category pills, category filter sheet, search,
/// expandable FAQ cards with related guides/actions, helpfulness feedback,
/// localization support (EN/TE/HI), offline/empty states, and tablet layout.
class FaqsScreen extends ConsumerStatefulWidget {
  const FaqsScreen({
    super.key,
    this.initialCategoryId = 'all',
    this.initialExpandedFaqId,
    this.isOffline = false,
  });

  final String initialCategoryId;
  final String? initialExpandedFaqId;
  final bool isOffline;

  @override
  ConsumerState<FaqsScreen> createState() => _FaqsScreenState();
}

class _FaqsScreenState extends ConsumerState<FaqsScreen> {
  static const String _langPrefKey = 'healora_app_language';

  final TextEditingController _searchController = TextEditingController();
  late String _selectedCategoryId;
  String? _expandedFaqId;
  String _language = 'English';
  bool _isLoading = true;
  String? _loadError;
  Map<String, bool> _feedbackById = {};
  final Set<String> _feedbackErrors = {};
  List<HelpFaqEntry> _dynamicFaqs = const [];

  List<HelpFaqEntry> get _allFaqsMerged {
    if (_dynamicFaqs.isEmpty) return HelpCentreCatalog.popularFaqs;
    final seen = {for (final f in HelpCentreCatalog.popularFaqs) f.id};
    return [
      ...HelpCentreCatalog.popularFaqs,
      for (final f in _dynamicFaqs)
        if (!seen.contains(f.id)) f,
    ];
  }

  @override
  void initState() {
    super.initState();
    _selectedCategoryId = widget.initialCategoryId;
    _expandedFaqId = widget.initialExpandedFaqId;
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString(_langPrefKey) ?? 'English';
      var feedback = await loadFaqFeedbackMap();
      var remoteFaqs = const <HelpFaqEntry>[];
      if (!kUseMockData) {
        try {
          final api = ref.read(phase3ApiServiceProvider);
          final remoteMap = await api.fetchFaqFeedbackMap();
          if (remoteMap.isNotEmpty) {
            feedback = {...feedback, ...remoteMap};
          }
          remoteFaqs = await api.fetchDynamicFaqs();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _language = lang;
        _feedbackById = Map<String, bool>.from(feedback);
        _dynamicFaqs = remoteFaqs;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Something went wrong while retrieving the FAQs.';
      });
    }
  }

  List<_FaqCategoryOption> get _categoryOptions {
    final all = _allFaqsMerged;
    int countFor(String topicId) =>
        all.where((f) => f.topicId == topicId).length;
    return [
      _FaqCategoryOption(
        id: 'all',
        label: 'All Categories',
        count: all.length,
      ),
      _FaqCategoryOption(
        id: 'getting_started',
        label: 'Getting Started',
        count: countFor('getting_started'),
      ),
      _FaqCategoryOption(
        id: 'account_profile',
        label: 'Account & Profile',
        count: countFor('account_profile'),
      ),
      _FaqCategoryOption(
        id: 'privacy_security',
        label: 'Privacy & Security',
        count: countFor('privacy_security'),
      ),
    ];
  }

  List<HelpFaqEntry> get _filteredFaqs {
    final query = _searchController.text.trim().toLowerCase();
    return _allFaqsMerged.where((f) {
      if (_selectedCategoryId != 'all' && f.topicId != _selectedCategoryId) {
        return false;
      }
      if (query.isEmpty) return true;
      final hay = [
        f.question,
        f.answer,
        f.topicLabel,
        f.questionTe ?? '',
        f.answerTe ?? '',
        f.questionHi ?? '',
        f.answerHi ?? '',
      ].join(' ').toLowerCase();
      return hay.contains(query);
    }).toList();
  }

  String _selectedCategoryLabel(_FaqStrings strings) {
    if (_selectedCategoryId == 'all') return 'All Questions';
    for (final cat in _categoryOptions) {
      if (cat.id == _selectedCategoryId) return cat.label;
    }
    return strings.allChip;
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _selectedCategoryId = 'all';
    });
  }

  Future<void> _submitFeedback(String faqId, bool helpful) async {
    setState(() {
      _feedbackErrors.remove(faqId);
      _feedbackById = {..._feedbackById, faqId: helpful};
    });
    try {
      await saveFaqFeedbackLocally(faqId, helpful);
      if (!kUseMockData) {
        try {
          await ref
              .read(phase3ApiServiceProvider)
              .submitFaqFeedback(faqId, helpful);
        } catch (_) {}
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _feedbackById.remove(faqId);
        _feedbackErrors.add(faqId);
      });
    }
  }

  void _openContactSupport() {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/support');
    }
  }

  void _openHelpCentre() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (router != null) {
      router.push('/help-centre');
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;
    final strings = _FaqStrings.forLanguage(_language);

    final query = _searchController.text.trim();
    final filtered = _filteredFaqs;
    final isFiltered = query.isNotEmpty || _selectedCategoryId != 'all';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _FaqsTopBar(
              title: strings.appBarTitle,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _isLoading
                  ? _FaqsLoadingSkeleton(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                    )
                  : _loadError != null
                      ? _FaqsLoadErrorState(
                          message: _loadError!,
                          primaryColor: primaryColor,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          subtleText: subtleText,
                          onRetry: _loadInitialData,
                          onBackHelpCentre: _openHelpCentre,
                        )
                      : isTablet
                          ? _buildTabletBody(
                              strings: strings,
                              query: query,
                              filtered: filtered,
                              isFiltered: isFiltered,
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              primaryColor: primaryColor,
                              subtleText: subtleText,
                            )
                          : _buildMobileBody(
                              strings: strings,
                              query: query,
                              filtered: filtered,
                              isFiltered: isFiltered,
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              primaryColor: primaryColor,
                              subtleText: subtleText,
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBody({
    required _FaqStrings strings,
    required String query,
    required List<HelpFaqEntry> filtered,
    required bool isFiltered,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
      children: [
        if (widget.isOffline) ...[
          _OfflineFaqsBanner(
            text: strings.offlineBanner,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
          ),
          const SizedBox(height: 12),
        ] else ...[
          _FaqsHeroCard(
            strings: strings,
            isDark: isDark,
          ),
          const SizedBox(height: 14),
        ],
        _FaqsSearchBar(
          controller: _searchController,
          hint: strings.searchHint,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onChanged: (_) => setState(() {}),
          onClear: () {
            _searchController.clear();
            setState(() {});
          },
        ),
        const SizedBox(height: 12),
        _CategoryChipsStrip(
          options: _categoryOptions,
          allLabel: strings.allChip,
          selectedId: _selectedCategoryId,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          onSelect: (id) => setState(() => _selectedCategoryId = id),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          _FaqsEmptyState(
            hasSearchQuery: query.isNotEmpty,
            primaryColor: primaryColor,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onClearSearch: () {
              _searchController.clear();
              setState(() {});
            },
            onBrowseAll: _clearFilters,
            onContactSupport: _openContactSupport,
          )
        else ...[
          _QuestionCountRow(
            query: query,
            categoryLabel: _selectedCategoryLabel(strings),
            count: filtered.length,
            showClearFilters: isFiltered,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onClearFilters: _clearFilters,
          ),
          const SizedBox(height: 10),
          _buildFaqCardsList(
            faqs: filtered,
            strings: strings,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
          ),
        ],
        const SizedBox(height: 18),
        _DidntFindAnswerCard(
          strings: strings,
          isDark: isDark,
          primaryColor: primaryColor,
          onContactSupport: _openContactSupport,
          onBrowseHelpCentre: _openHelpCentre,
        ),
        const SizedBox(height: 14),
        _FaqsDisclaimerCard(
          text: strings.disclaimer,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required _FaqStrings strings,
    required String query,
    required List<HelpFaqEntry> filtered,
    required bool isFiltered,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 36),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.isOffline) ...[
                      _OfflineFaqsBanner(
                        text: strings.offlineBanner,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 12),
                    ],
                    _FaqsHeroCard(
                      strings: strings,
                      isDark: isDark,
                    ),
                    const SizedBox(height: 14),
                    _FaqsSearchBar(
                      controller: _searchController,
                      hint: strings.searchHint,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onChanged: (_) => setState(() {}),
                      onClear: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    ),
                    const SizedBox(height: 16),
                    _DidntFindAnswerCard(
                      strings: strings,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      onContactSupport: _openContactSupport,
                      onBrowseHelpCentre: _openHelpCentre,
                    ),
                    const SizedBox(height: 14),
                    _FaqsDisclaimerCard(
                      text: strings.disclaimer,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _CategoryChipsStrip(
                      options: _categoryOptions,
                      allLabel: strings.allChip,
                      selectedId: _selectedCategoryId,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      onSelect: (id) =>
                          setState(() => _selectedCategoryId = id),
                    ),
                    const SizedBox(height: 16),
                    if (filtered.isEmpty)
                      _FaqsEmptyState(
                        hasSearchQuery: query.isNotEmpty,
                        primaryColor: primaryColor,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                        onClearSearch: () {
                          _searchController.clear();
                          setState(() {});
                        },
                        onBrowseAll: _clearFilters,
                        onContactSupport: _openContactSupport,
                      )
                    else ...[
                      _QuestionCountRow(
                        query: query,
                        categoryLabel: _selectedCategoryLabel(strings),
                        count: filtered.length,
                        showClearFilters: isFiltered,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onClearFilters: _clearFilters,
                      ),
                      const SizedBox(height: 10),
                      _buildFaqCardsList(
                        faqs: filtered,
                        strings: strings,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFaqCardsList({
    required List<HelpFaqEntry> faqs,
    required _FaqStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Column(
      children: [
        for (var i = 0; i < faqs.length; i++) ...[
          _FaqAccordionCard(
            faq: faqs[i],
            language: _language,
            strings: strings,
            expanded: _expandedFaqId == faqs[i].id,
            feedback: _feedbackById[faqs[i].id],
            hasFeedbackError: _feedbackErrors.contains(faqs[i].id),
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onToggle: () => setState(() {
              _expandedFaqId =
                  _expandedFaqId == faqs[i].id ? null : faqs[i].id;
            }),
            onOpenGuide: (guide) => showHelpGuideReaderSheet(context, guide),
            onActionTap: (route) {
              final router = GoRouter.maybeOf(context);
              if (router != null) {
                router.push(route);
              }
            },
            onVote: (helpful) => _submitFeedback(faqs[i].id, helpful),
            onContactSupport: _openContactSupport,
          ),
          if (i < faqs.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _FaqsTopBar extends StatelessWidget {
  const _FaqsTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
    required this.onBack,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _TopSquareButton(
              icon: Icons.arrow_back,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

class _TopSquareButton extends StatelessWidget {
  const _TopSquareButton({
    required this.icon,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20),
        ),
      ),
    );
  }
}

class _FaqsHeroCard extends StatelessWidget {
  const _FaqsHeroCard({
    required this.strings,
    required this.isDark,
  });

  final _FaqStrings strings;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0B554A), Color(0xFF083E37)]
              : const [Color(0xFF0A7465), Color(0xFF075C50)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                strings.heroEyebrow,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const Spacer(),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.fileQuestion,
                  size: 17,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            strings.heroTitle,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            strings.heroSubtitle,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.88),
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqsSearchBar extends StatelessWidget {
  const _FaqsSearchBar({
    required this.controller,
    required this.hint,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String hint;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: controller.text.isNotEmpty ? primaryColor : borderColor,
        ),
      ),
      child: Row(
        children: [
          Icon(LucideIcons.search, size: 18, color: subtleText),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              onChanged: onChanged,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: TextStyle(fontSize: 13.5, color: subtleText),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                constraints: const BoxConstraints(),
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            GestureDetector(
              onTap: onClear,
              child: Icon(Icons.close_rounded, size: 18, color: subtleText),
            ),
        ],
      ),
    );
  }
}

class _CategoryChipsStrip extends StatelessWidget {
  const _CategoryChipsStrip({
    required this.options,
    required this.allLabel,
    required this.selectedId,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onSelect,
  });

  final List<_FaqCategoryOption> options;
  final String allLabel;
  final String selectedId;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: options.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final opt = options[index];
          final selected = opt.id == selectedId;
          final label = opt.id == 'all' ? allLabel : opt.label;
          return Material(
            color: selected ? primaryColor : surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(
                color: selected ? primaryColor : borderColor,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => onSelect(opt.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Center(
                  child: Text(
                    label,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : null,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _QuestionCountRow extends StatelessWidget {
  const _QuestionCountRow({
    required this.query,
    required this.categoryLabel,
    required this.count,
    required this.showClearFilters,
    required this.primaryColor,
    required this.subtleText,
    required this.onClearFilters,
  });

  final String query;
  final String categoryLabel;
  final int count;
  final bool showClearFilters;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onClearFilters;

  @override
  Widget build(BuildContext context) {
    final prefix = query.isNotEmpty
        ? 'Search results for "$query"'
        : categoryLabel;
    final unit = count == 1 ? 'question' : 'questions';

    return Row(
      children: [
        Expanded(
          child: Text(
            '$prefix — $count $unit',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: subtleText,
            ),
          ),
        ),
        if (showClearFilters)
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onClearFilters,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                'Clear Filters',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: primaryColor,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FaqAccordionCard extends StatelessWidget {
  const _FaqAccordionCard({
    required this.faq,
    required this.language,
    required this.strings,
    required this.expanded,
    required this.feedback,
    required this.hasFeedbackError,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onToggle,
    required this.onOpenGuide,
    required this.onActionTap,
    required this.onVote,
    required this.onContactSupport,
  });

  final HelpFaqEntry faq;
  final String language;
  final _FaqStrings strings;
  final bool expanded;
  final bool? feedback;
  final bool hasFeedbackError;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onToggle;
  final ValueChanged<HelpGuideItem> onOpenGuide;
  final ValueChanged<String> onActionTap;
  final ValueChanged<bool> onVote;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    final relatedGuide = HelpCentreCatalog.guideById(faq.relatedGuideId);
    final showFallbackBanner =
        (language == 'Telugu' || language == 'Hindi') &&
            !faq.hasTranslationFor(language);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: expanded ? primaryColor : borderColor,
          width: expanded ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      faq.localizedQuestion(language),
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: expanded ? primaryColor : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: expanded ? primaryColor : subtleText,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showFallbackBanner) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2B2416)
                            : const Color(0xFFFFF8EC),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFF59E0B)
                              .withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.languages,
                            size: 15,
                            color: Color(0xFFD97706),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'This answer is currently shown in English because a $language translation is not yet available.',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: subtleText,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text(
                    faq.localizedAnswer(language),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: subtleText,
                      height: 1.45,
                    ),
                  ),
                  if (relatedGuide != null) ...[
                    const SizedBox(height: 12),
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onOpenGuide(relatedGuide),
                      child: Container(
                        padding: const EdgeInsets.all(11),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurfaceAlt
                              : const Color(0xFFF7FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3330)
                                    : const Color(0xFFE6F7F4),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                LucideIcons.bookOpen,
                                size: 15,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Related guide · ${relatedGuide.readTime}',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: primaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    relatedGuide.title,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: subtleText,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (faq.actionLabel != null &&
                      faq.actionRoute != null &&
                      relatedGuide == null) ...[
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () => onActionTap(faq.actionRoute!),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            faq.actionLabel!,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward_rounded, size: 15),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Divider(height: 1, color: borderColor),
                  const SizedBox(height: 10),
                  if (hasFeedbackError)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF2D161A)
                            : const Color(0xFFFEF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.circleAlert,
                            size: 15,
                            color: AppColors.error,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "Couldn't save your feedback. Please try again.",
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark
                                    ? const Color(0xFFFCA5A5)
                                    : AppColors.error,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (feedback == null) ...[
                    Text(
                      strings.wasHelpful,
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _FeedbackPill(
                          icon: LucideIcons.thumbsUp,
                          label: strings.yesHelpful,
                          surfaceColor: isDark
                              ? AppColors.darkSurfaceAlt
                              : const Color(0xFFF8FAFC),
                          borderColor: borderColor,
                          onTap: () => onVote(true),
                        ),
                        _FeedbackPill(
                          icon: LucideIcons.thumbsDown,
                          label: strings.noNotHelpful,
                          surfaceColor: isDark
                              ? AppColors.darkSurfaceAlt
                              : const Color(0xFFF8FAFC),
                          borderColor: borderColor,
                          onTap: () => onVote(false),
                        ),
                      ],
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Icon(
                          feedback == true
                              ? LucideIcons.smile
                              : LucideIcons.info,
                          size: 15,
                          color: primaryColor,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            strings.thankYou,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: subtleText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (feedback == false) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (relatedGuide != null)
                            OutlinedButton(
                              onPressed: () => onOpenGuide(relatedGuide),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                side: BorderSide(color: borderColor),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Read Related Guide',
                                style: TextStyle(fontSize: 12),
                              ),
                            ),
                          OutlinedButton(
                            onPressed: onContactSupport,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 34),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              side: BorderSide(color: borderColor),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: Text(
                              strings.contactSupport,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FeedbackPill extends StatelessWidget {
  const _FeedbackPill({
    required this.icon,
    required this.label,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DidntFindAnswerCard extends StatelessWidget {
  const _DidntFindAnswerCard({
    required this.strings,
    required this.isDark,
    required this.primaryColor,
    required this.onContactSupport,
    required this.onBrowseHelpCentre,
  });

  final _FaqStrings strings;
  final bool isDark;
  final Color primaryColor;
  final VoidCallback onContactSupport;
  final VoidCallback onBrowseHelpCentre;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF103F3B) : Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.headphones,
                  size: 18,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.didntFindTitle,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      strings.didntFindSubtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: onContactSupport,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                strings.contactSupport,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onBrowseHelpCentre,
            child: Text(
              strings.browseHelpCentre,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqsDisclaimerCard extends StatelessWidget {
  const _FaqsDisclaimerCard({
    required this.text,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final String text;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, size: 17, color: subtleText),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineFaqsBanner extends StatelessWidget {
  const _OfflineFaqsBanner({
    required this.text,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final String text;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.wifiOff, size: 17, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqsEmptyState extends StatelessWidget {
  const _FaqsEmptyState({
    required this.hasSearchQuery,
    required this.primaryColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onClearSearch,
    required this.onBrowseAll,
    required this.onContactSupport,
  });

  final bool hasSearchQuery;
  final Color primaryColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onClearSearch;
  final VoidCallback onBrowseAll;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(
              hasSearchQuery
                  ? LucideIcons.search
                  : LucideIcons.fileQuestion,
              size: 26,
              color: primaryColor,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            hasSearchQuery
                ? 'No matching questions found.'
                : 'No questions available yet.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            hasSearchQuery
                ? 'Try another keyword or browse a different category.'
                : "We're working on adding more helpful answers.",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: subtleText),
          ),
          const SizedBox(height: 18),
          if (hasSearchQuery) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onClearSearch,
                child: const Text('Clear Search'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onBrowseAll,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                child: const Text('Browse All Questions'),
              ),
            ),
          ] else ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onBrowseAll,
                child: const Text('Browse All Questions'),
              ),
            ),
          ],
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: onContactSupport,
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Contact Support'),
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqsLoadingSkeleton extends StatelessWidget {
  const _FaqsLoadingSkeleton({
    required this.surfaceColor,
    required this.borderColor,
  });

  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final shimmer = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurfaceAlt
        : const Color(0xFFE9EEF3);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          height: 140,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          height: 46,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Container(
              width: 56,
              height: 32,
              decoration: BoxDecoration(
                color: shimmer,
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 112,
              height: 32,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < 4; i++) ...[
          Container(
            height: 54,
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _FaqsLoadErrorState extends StatelessWidget {
  const _FaqsLoadErrorState({
    required this.message,
    required this.primaryColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onRetry,
    required this.onBackHelpCentre,
  });

  final String message;
  final Color primaryColor;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onRetry;
  final VoidCallback onBackHelpCentre;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.circleAlert,
                size: 26,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Couldn't load questions.",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onRetry,
                child: const Text('Retry'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onBackHelpCentre,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                child: const Text('Back to Help Centre'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
