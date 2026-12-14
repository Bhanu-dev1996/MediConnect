import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/profile/presentation/profile_sheets.dart';
import 'package:mediconnect/features/support/presentation/faqs_screen.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/help_centre_subscreens.dart';

enum _SearchTabFilter { all, articles, faqs }

/// Unified Help Centre screen providing live search across guides and FAQs,
/// quick help tiles, 10 browseable topics, recent ticket tracking, and support.
class HelpCentreScreen extends ConsumerStatefulWidget {
  const HelpCentreScreen({super.key});

  @override
  ConsumerState<HelpCentreScreen> createState() => _HelpCentreScreenState();
}

class _HelpCentreScreenState extends ConsumerState<HelpCentreScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final GlobalKey _faqsKey = GlobalKey();

  _SearchTabFilter _searchFilter = _SearchTabFilter.all;
  String? _expandedFaqId = 'faq_reset_pw';
  bool _showAllGuides = false;
  List<RecentSupportRequest> _tickets = const [];
  List<HelpGuideItem> _dynamicGuides = const [];
  List<HelpFaqEntry> _dynamicFaqs = const [];

  @override
  void initState() {
    super.initState();
    _searchFocusNode.addListener(_onFocusChange);
    _loadTickets();
    _loadDynamicHelpContent();
  }

  Future<void> _loadDynamicHelpContent() async {
    if (kUseMockData) return;
    try {
      final api = ref.read(phase3ApiServiceProvider);
      final articles = await api.fetchSupportArticles();
      final faqs = await api.fetchDynamicFaqs();
      if (!mounted) return;
      setState(() {
        _dynamicGuides = articles;
        _dynamicFaqs = faqs;
      });
    } catch (_) {}
  }

  List<HelpGuideItem> get _allGuidesMerged {
    if (_dynamicGuides.isEmpty) return HelpCentreCatalog.guides;
    final seen = {for (final g in HelpCentreCatalog.guides) g.id};
    return [
      ...HelpCentreCatalog.guides,
      for (final g in _dynamicGuides)
        if (!seen.contains(g.id)) g,
    ];
  }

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
  void dispose() {
    _searchFocusNode.removeListener(_onFocusChange);
    _searchFocusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  Future<void> _loadTickets() async {
    var loaded = await loadRecentSupportTickets();
    if (!kUseMockData) {
      try {
        loaded = await ref.read(phase3ApiServiceProvider).fetchSupportTickets();
        await saveAllSupportTicketsLocally(loaded);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _tickets = loaded);
  }

  Future<void> _openContactSupport() async {
    await context.push('/support');
    if (mounted) {
      await _loadTickets();
    }
  }

  Future<void> _openFaqs({String? expandedFaqId}) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final path =
          expandedFaqId == null ? '/faqs' : '/faqs?faq=$expandedFaqId';
      await router.push(path);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FaqsScreen(initialExpandedFaqId: expandedFaqId),
        ),
      );
    }
  }

  void _openTopic(HelpTopicItem topic) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HelpTopicDetailScreen(
          topic: topic,
          onOpenContactSupport: _openContactSupport,
          onOpenTickets: () => showMySupportTicketsSheet(
            context,
            tickets: _tickets,
            onContactSupport: _openContactSupport,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;

    final query = _searchController.text.trim();
    final lowerQuery = query.toLowerCase();
    final isSearching = query.isNotEmpty;
    final showPopularSearches =
        _searchFocusNode.hasFocus && !isSearching;

    final matchedGuides = isSearching
        ? _allGuidesMerged.where((g) {
            return '${g.title} ${g.summary} ${g.topicLabel} ${g.body}'
                .toLowerCase()
                .contains(lowerQuery);
          }).toList()
        : const <HelpGuideItem>[];

    final matchedFaqs = isSearching
        ? _allFaqsMerged.where((f) {
            return '${f.question} ${f.answer} ${f.topicLabel}'
                .toLowerCase()
                .contains(lowerQuery);
          }).toList()
        : const <HelpFaqEntry>[];

    return Scaffold(
      body: SafeArea(
        child: isTablet
            ? _buildTabletBody(
                context: context,
                isDark: isDark,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                isSearching: isSearching,
                showPopularSearches: showPopularSearches,
                matchedGuides: matchedGuides,
                matchedFaqs: matchedFaqs,
              )
            : _buildMobileBody(
                context: context,
                isDark: isDark,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                isSearching: isSearching,
                showPopularSearches: showPopularSearches,
                matchedGuides: matchedGuides,
                matchedFaqs: matchedFaqs,
              ),
      ),
    );
  }

  Widget _buildMobileBody({
    required BuildContext context,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
    required bool isSearching,
    required bool showPopularSearches,
    required List<HelpGuideItem> matchedGuides,
    required List<HelpFaqEntry> matchedFaqs,
  }) {
    final recentTicket = _tickets.isNotEmpty ? _tickets.first : null;

    return Column(
      children: [
        _HelpTopBar(
          title: isSearching ? 'Search Results' : 'Help Centre',
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onBack: () {
            if (isSearching) {
              _searchController.clear();
              _searchFocusNode.unfocus();
              setState(() {});
            } else {
              Navigator.of(context).maybePop();
            }
          },
          onTicketsTap: () => showMySupportTicketsSheet(
            context,
            tickets: _tickets,
            onContactSupport: _openContactSupport,
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
            children: [
              if (!isSearching && !showPopularSearches) ...[
                _HelpHeroCard(isDark: isDark),
                const SizedBox(height: 14),
              ],
              _HelpSearchBar(
                controller: _searchController,
                focusNode: _searchFocusNode,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                onChanged: (_) => setState(() {}),
                onClear: () {
                  _searchController.clear();
                  setState(() {});
                },
              ),
              const SizedBox(height: 16),
              if (showPopularSearches)
                _PopularSearchesList(
                  terms: HelpCentreCatalog.popularSearches,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onSelect: (term) {
                    _searchController.text = term;
                    _searchFocusNode.unfocus();
                    setState(() {});
                  },
                )
              else if (isSearching)
                _HelpSearchResultsSection(
                  filter: _searchFilter,
                  matchedGuides: matchedGuides,
                  matchedFaqs: matchedFaqs,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onFilterChanged: (f) => setState(() => _searchFilter = f),
                  onGuideTap: (g) => showHelpGuideReaderSheet(context, g),
                  onFaqTap: (f) {
                    if (f.actionRoute != null) {
                      context.push(f.actionRoute!);
                    }
                  },
                  onTryAnotherSearch: () {
                    _searchController.clear();
                    _searchFocusNode.requestFocus();
                    setState(() {});
                  },
                  onContactSupport: _openContactSupport,
                )
              else ...[
                _QuickHelpGrid(
                  activeTicketsCount:
                      _tickets.where((t) => t.isActive).length,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onFaqsTap: _openFaqs,
                  onContactTap: _openContactSupport,
                  onTicketsTap: () async {
                    await showMySupportTicketsSheet(
                      context,
                      tickets: _tickets,
                      onContactSupport: _openContactSupport,
                    );
                    if (mounted) await _loadTickets();
                  },
                  onFeedbackTap: () => showSendFeedbackSheet(context, ref),
                ),
                const SizedBox(height: 20),
                _BrowseTopicsSection(
                  topics: HelpCentreCatalog.topics,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                  onTopicTap: _openTopic,
                ),
                const SizedBox(height: 20),
                _PopularQuestionsSection(
                  sectionKey: _faqsKey,
                  faqs: HelpCentreCatalog.popularFaqs.take(5).toList(),
                  showViewAll: true,
                  expandedFaqId: _expandedFaqId,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                  onViewAll: () => _openFaqs(),
                  onToggleFaq: (id) => setState(
                    () => _expandedFaqId = _expandedFaqId == id ? null : id,
                  ),
                  onActionTap: (route) => context.push(route),
                ),
                const SizedBox(height: 20),
                _HelpfulGuidesSection(
                  guides: _showAllGuides
                      ? HelpCentreCatalog.guides
                      : HelpCentreCatalog.guides.take(3).toList(),
                  showViewAll: !_showAllGuides,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                  onViewAll: () => setState(() => _showAllGuides = true),
                  onGuideTap: (g) => showHelpGuideReaderSheet(context, g),
                ),
                if (recentTicket != null) ...[
                  const SizedBox(height: 20),
                  _RecentRequestCard(
                    ticket: recentTicket,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                    onViewTicket: () async {
                      await context.push('/support-tickets/${recentTicket.id}');
                      if (mounted) await _loadTickets();
                    },
                  ),
                ],
                const SizedBox(height: 20),
                _StillNeedHelpCard(
                  isDark: isDark,
                  subtleText: subtleText,
                  onContactSupport: _openContactSupport,
                  onViewTickets: () => showMySupportTicketsSheet(
                    context,
                    tickets: _tickets,
                    onContactSupport: _openContactSupport,
                  ),
                ),
                const SizedBox(height: 16),
                _UrgentMedicalHelpCard(
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  subtleText: subtleText,
                ),
                const SizedBox(height: 16),
                _HelpLegalLinksCard(
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  subtleText: subtleText,
                  onTerms: () => context.push('/terms'),
                  onPrivacy: () => context.push('/privacy'),
                  onAbout: () => showAboutHealoraSheet(context),
                ),
                const SizedBox(height: 20),
                _HelpBrandFooter(subtleText: subtleText),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required BuildContext context,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
    required bool isSearching,
    required bool showPopularSearches,
    required List<HelpGuideItem> matchedGuides,
    required List<HelpFaqEntry> matchedFaqs,
  }) {
    final recentTicket = _tickets.isNotEmpty ? _tickets.first : null;

    return Column(
      children: [
        _HelpTopBar(
          title: 'Help Centre',
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onBack: () => Navigator.of(context).maybePop(),
          onTicketsTap: () => showMySupportTicketsSheet(
            context,
            tickets: _tickets,
            onContactSupport: _openContactSupport,
          ),
        ),
        Divider(height: 1, color: borderColor),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _HelpHeroCard(isDark: isDark),
                      const SizedBox(height: 14),
                      _HelpSearchBar(
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        onChanged: (_) => setState(() {}),
                        onClear: () {
                          _searchController.clear();
                          setState(() {});
                        },
                      ),
                      const SizedBox(height: 16),
                      _QuickHelpGrid(
                        activeTicketsCount:
                            _tickets.where((t) => t.isActive).length,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onFaqsTap: _openFaqs,
                        onContactTap: _openContactSupport,
                        onTicketsTap: () async {
                          await showMySupportTicketsSheet(
                            context,
                            tickets: _tickets,
                            onContactSupport: _openContactSupport,
                          );
                          if (mounted) await _loadTickets();
                        },
                        onFeedbackTap: () =>
                            showSendFeedbackSheet(context, ref),
                      ),
                      if (recentTicket != null) ...[
                        const SizedBox(height: 16),
                        _RecentRequestCard(
                          ticket: recentTicket,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                          onViewTicket: () async {
                            await context
                                .push('/support-tickets/${recentTicket.id}');
                            if (mounted) await _loadTickets();
                          },
                        ),
                      ],
                      const SizedBox(height: 16),
                      _StillNeedHelpCard(
                        isDark: isDark,
                        subtleText: subtleText,
                        onContactSupport: _openContactSupport,
                        onViewTickets: () => showMySupportTicketsSheet(
                          context,
                          tickets: _tickets,
                          onContactSupport: _openContactSupport,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _UrgentMedicalHelpCard(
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
                      if (isSearching)
                        _HelpSearchResultsSection(
                          filter: _searchFilter,
                          matchedGuides: matchedGuides,
                          matchedFaqs: matchedFaqs,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          onFilterChanged: (f) =>
                              setState(() => _searchFilter = f),
                          onGuideTap: (g) =>
                              showHelpGuideReaderSheet(context, g),
                          onFaqTap: (f) {
                            if (f.actionRoute != null) {
                              context.push(f.actionRoute!);
                            }
                          },
                          onTryAnotherSearch: () {
                            _searchController.clear();
                            _searchFocusNode.requestFocus();
                            setState(() {});
                          },
                          onContactSupport: _openContactSupport,
                        )
                      else ...[
                        _BrowseTopicsSection(
                          topics: HelpCentreCatalog.topics,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                          onTopicTap: _openTopic,
                        ),
                        const SizedBox(height: 20),
                        _PopularQuestionsSection(
                          sectionKey: _faqsKey,
                          faqs: HelpCentreCatalog.popularFaqs.take(5).toList(),
                          showViewAll: true,
                          expandedFaqId: _expandedFaqId,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                          onViewAll: () => _openFaqs(),
                          onToggleFaq: (id) => setState(
                            () => _expandedFaqId =
                                _expandedFaqId == id ? null : id,
                          ),
                          onActionTap: (route) => context.push(route),
                        ),
                        const SizedBox(height: 20),
                        _HelpfulGuidesSection(
                          guides: _showAllGuides
                              ? HelpCentreCatalog.guides
                              : HelpCentreCatalog.guides.take(4).toList(),
                          showViewAll: !_showAllGuides,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                          onViewAll: () =>
                              setState(() => _showAllGuides = true),
                          onGuideTap: (g) =>
                              showHelpGuideReaderSheet(context, g),
                        ),
                        const SizedBox(height: 20),
                        _HelpLegalLinksCard(
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          subtleText: subtleText,
                          onTerms: () => context.push('/terms'),
                          onPrivacy: () => context.push('/privacy'),
                          onAbout: () => showAboutHealoraSheet(context),
                        ),
                        const SizedBox(height: 20),
                        _HelpBrandFooter(subtleText: subtleText),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HelpTopBar extends StatelessWidget {
  const _HelpTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
    required this.onBack,
    required this.onTicketsTap,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onBack;
  final VoidCallback onTicketsTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            Material(
              color: surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onBack,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.arrow_back_rounded, size: 20),
                ),
              ),
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ),
            Material(
              color: surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTicketsTap,
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(LucideIcons.ticket, size: 18),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HelpHeroCard extends StatelessWidget {
  const _HelpHeroCard({required this.isDark});

  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0A6B60), Color(0xFF064841)]
              : const [Color(0xFF087F72), Color(0xFF066359)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'HEALORA SUPPORT',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.headphones,
                  size: 15,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'How can we help you?',
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Find answers, explore helpful guides and get the support you need.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpSearchBar extends StatelessWidget {
  const _HelpSearchBar({
    required this.controller,
    required this.focusNode,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final active = focusNode.hasFocus || controller.text.trim().isNotEmpty;
    return TextField(
      key: const Key('helpCentreSearchField'),
      controller: controller,
      focusNode: focusNode,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Search for help...',
        filled: true,
        fillColor: surfaceColor,
        prefixIcon: Icon(
          LucideIcons.search,
          size: 18,
          color: active
              ? primaryColor
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onClear,
              )
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: active ? primaryColor : borderColor,
            width: active ? 1.5 : 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryColor, width: 1.6),
        ),
      ),
    );
  }
}

class _PopularSearchesList extends StatelessWidget {
  const _PopularSearchesList({
    required this.terms,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onSelect,
  });

  final List<String> terms;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Popular Searches',
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: subtleText,
          ),
        ),
        const SizedBox(height: 10),
        for (final t in terms) ...[
          Material(
            color: surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: borderColor),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onSelect(t),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(LucideIcons.trendingUp, size: 15, color: primaryColor),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        t,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded,
                        size: 18, color: subtleText),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _HelpSearchResultsSection extends StatelessWidget {
  const _HelpSearchResultsSection({
    required this.filter,
    required this.matchedGuides,
    required this.matchedFaqs,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onFilterChanged,
    required this.onGuideTap,
    required this.onFaqTap,
    required this.onTryAnotherSearch,
    required this.onContactSupport,
  });

  final _SearchTabFilter filter;
  final List<HelpGuideItem> matchedGuides;
  final List<HelpFaqEntry> matchedFaqs;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<_SearchTabFilter> onFilterChanged;
  final ValueChanged<HelpGuideItem> onGuideTap;
  final ValueChanged<HelpFaqEntry> onFaqTap;
  final VoidCallback onTryAnotherSearch;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    final showGuides = filter != _SearchTabFilter.faqs ? matchedGuides : const <HelpGuideItem>[];
    final showFaqs = filter != _SearchTabFilter.articles ? matchedFaqs : const <HelpFaqEntry>[];
    final total = showGuides.length + showFaqs.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final tab in const [
              (_SearchTabFilter.all, 'All'),
              (_SearchTabFilter.articles, 'Articles'),
              (_SearchTabFilter.faqs, 'FAQs'),
            ]) ...[
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => onFilterChanged(tab.$1),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    color: filter == tab.$1 ? primaryColor : surfaceColor,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: filter == tab.$1 ? primaryColor : borderColor,
                    ),
                  ),
                  child: Text(
                    tab.$2,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: filter == tab.$1 ? Colors.white : subtleText,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            const Spacer(),
            Text(
              '$total ${total == 1 ? 'result' : 'results'}',
              style: TextStyle(fontSize: 12, color: subtleText),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (total == 0)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(LucideIcons.searchX, size: 22, color: primaryColor),
                ),
                const SizedBox(height: 14),
                const Text(
                  "We couldn't find an answer.",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Try a different keyword or contact our support team for further assistance.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: subtleText),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: onTryAnotherSearch,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  child: const Text('Try Another Search'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: onContactSupport,
                  child: const Text('Contact Support'),
                ),
              ],
            ),
          )
        else ...[
          for (final g in showGuides) ...[
            Material(
              color: surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onGuideTap(g),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3330)
                              : const Color(0xFFE6F7F4),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(LucideIcons.bookOpen,
                            size: 18, color: primaryColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Article · ${g.topicLabel}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                            Text(
                              g.title,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              g.summary,
                              style: TextStyle(fontSize: 12, color: subtleText),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: subtleText),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
          for (final f in showFaqs) ...[
            Material(
              color: surfaceColor,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: borderColor),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => onFaqTap(f),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3330)
                              : const Color(0xFFE6F7F4),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        child: Icon(LucideIcons.messageCircleQuestion,
                            size: 18, color: primaryColor),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'FAQ · ${f.topicLabel}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                            Text(
                              f.question,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              f.answer,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: subtleText),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: subtleText),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _QuickHelpGrid extends StatelessWidget {
  const _QuickHelpGrid({
    required this.activeTicketsCount,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onFaqsTap,
    required this.onContactTap,
    required this.onTicketsTap,
    required this.onFeedbackTap,
  });

  final int activeTicketsCount;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onFaqsTap;
  final VoidCallback onContactTap;
  final VoidCallback onTicketsTap;
  final VoidCallback onFeedbackTap;

  @override
  Widget build(BuildContext context) {
    Widget card(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap, {
      String? pill,
    }) {
      return Expanded(
        child: Material(
          color: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3330)
                              : const Color(0xFFE6F7F4),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, size: 17, color: primaryColor),
                      ),
                      if (pill != null) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFE6F7F4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            pill,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: primaryColor,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: subtleText),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Quick Help',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(
                LucideIcons.helpCircle,
                'FAQs',
                'Find quick answers.',
                onFaqsTap,
              ),
              const SizedBox(width: 10),
              card(
                LucideIcons.headphones,
                'Contact Support',
                'Get help with an issue.',
                onContactTap,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              card(
                LucideIcons.ticket,
                'My Tickets',
                'Track your requests.',
                onTicketsTap,
                pill: activeTicketsCount > 0 ? '$activeTicketsCount active' : null,
              ),
              const SizedBox(width: 10),
              card(
                LucideIcons.messageSquare,
                'Send Feedback',
                'Share your experience.',
                onFeedbackTap,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BrowseTopicsSection extends StatelessWidget {
  const _BrowseTopicsSection({
    required this.topics,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onTopicTap,
  });

  final List<HelpTopicItem> topics;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final ValueChanged<HelpTopicItem> onTopicTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Browse by Topic',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Find help based on what you need.',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < topics.length; i++) ...[
                InkWell(
                  onTap: () => onTopicTap(topics[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3330)
                                : const Color(0xFFE6F7F4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            topics[i].icon,
                            size: 17,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                topics[i].title,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                topics[i].subtitle,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${topics[i].articleCount} articles',
                          style: TextStyle(fontSize: 11.5, color: subtleText),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: subtleText,
                        ),
                      ],
                    ),
                  ),
                ),
                if (i != topics.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _PopularQuestionsSection extends StatelessWidget {
  const _PopularQuestionsSection({
    required this.sectionKey,
    required this.faqs,
    required this.showViewAll,
    required this.expandedFaqId,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onViewAll,
    required this.onToggleFaq,
    required this.onActionTap,
  });

  final Key sectionKey;
  final List<HelpFaqEntry> faqs;
  final bool showViewAll;
  final String? expandedFaqId;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final VoidCallback onViewAll;
  final ValueChanged<String> onToggleFaq;
  final ValueChanged<String> onActionTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: sectionKey,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Popular Questions',
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (showViewAll)
              InkWell(
                onTap: onViewAll,
                child: Text(
                  'View All',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < faqs.length; i++) ...[
                Builder(
                  builder: (context) {
                    final faq = faqs[i];
                    final expanded = expandedFaqId == faq.id;
                    return InkWell(
                      onTap: () => onToggleFaq(faq.id),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    faq.question,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                Icon(
                                  expanded
                                      ? Icons.keyboard_arrow_up_rounded
                                      : Icons.keyboard_arrow_down_rounded,
                                  color: subtleText,
                                ),
                              ],
                            ),
                            if (expanded) ...[
                              const SizedBox(height: 8),
                              Text(
                                faq.answer,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  color: subtleText,
                                  height: 1.4,
                                ),
                              ),
                              if (faq.actionLabel != null &&
                                  faq.actionRoute != null) ...[
                                const SizedBox(height: 8),
                                InkWell(
                                  onTap: () => onActionTap(faq.actionRoute!),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        faq.actionLabel!,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: primaryColor,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: primaryColor,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (i != faqs.length - 1) Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _HelpfulGuidesSection extends StatelessWidget {
  const _HelpfulGuidesSection({
    required this.guides,
    required this.showViewAll,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onViewAll,
    required this.onGuideTap,
  });

  final List<HelpGuideItem> guides;
  final bool showViewAll;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final VoidCallback onViewAll;
  final ValueChanged<HelpGuideItem> onGuideTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Helpful Guides',
                style:
                    textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (showViewAll)
              InkWell(
                onTap: onViewAll,
                child: Text(
                  'View All Guides',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        for (final g in guides) ...[
          Material(
            color: surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: borderColor),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => onGuideTap(g),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3330)
                            : const Color(0xFFE6F7F4),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(
                        LucideIcons.bookOpen,
                        size: 18,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                g.topicLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: primaryColor,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                g.readTime,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            g.title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            g.summary,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: subtleText,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: subtleText),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _RecentRequestCard extends StatelessWidget {
  const _RecentRequestCard({
    required this.ticket,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onViewTicket,
  });

  final RecentSupportRequest ticket;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final VoidCallback onViewTicket;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Your Recent Request',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    ticket.id,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: subtleText,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFE6F7F4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ticket.status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                ticket.subject,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (ticket.updatedAt.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  'Last updated: ${ticket.updatedAt}',
                  style: TextStyle(fontSize: 11.5, color: subtleText),
                ),
              ],
              const SizedBox(height: 10),
              InkWell(
                onTap: onViewTicket,
                child: Text(
                  'View Ticket ->',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StillNeedHelpCard extends StatelessWidget {
  const _StillNeedHelpCard({
    required this.isDark,
    required this.subtleText,
    required this.onContactSupport,
    required this.onViewTickets,
  });

  final bool isDark;
  final Color subtleText;
  final VoidCallback onContactSupport;
  final VoidCallback onViewTickets;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF194B46) : const Color(0xFFB8EAE2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Still need help?',
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            "Couldn't find the answer you were looking for? Send us a support request.",
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: onContactSupport,
            child: const Text('Contact Support'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: onViewTickets,
            style: OutlinedButton.styleFrom(
              backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
            ),
            child: const Text('View My Tickets'),
          ),
        ],
      ),
    );
  }
}

class _UrgentMedicalHelpCard extends StatelessWidget {
  const _UrgentMedicalHelpCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, size: 17, color: subtleText),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Need urgent medical help?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  'Healora support is for application-related assistance and is not an emergency medical service. If you are experiencing a medical emergency, contact your local emergency services.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpLegalLinksCard extends StatelessWidget {
  const _HelpLegalLinksCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTerms,
    required this.onPrivacy,
    required this.onAbout,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTerms;
  final VoidCallback onPrivacy;
  final VoidCallback onAbout;

  @override
  Widget build(BuildContext context) {
    Widget row(String label, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
              ],
            ),
          ),
        );

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          row('Terms & Conditions', onTerms),
          Divider(height: 1, color: borderColor),
          row('Privacy Policy', onPrivacy),
          Divider(height: 1, color: borderColor),
          row('About Healora', onAbout),
        ],
      ),
    );
  }
}

class _HelpBrandFooter extends StatelessWidget {
  const _HelpBrandFooter({required this.subtleText});

  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const Text(
          'healora.',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Healthcare, closer to you.',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        const SizedBox(height: 2),
        Text(
          'Version 1.0.0 · Portfolio Demo',
          style: TextStyle(fontSize: 11, color: subtleText),
        ),
      ],
    );
  }
}
