import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full Help Article reader with reading progress, collapsible TOC jump links,
/// step-by-step instructions, interactive preview lightbox, callouts,
/// troubleshooting accordion, helpfulness survey, share sheet, and tablet layout.
class HelpArticleDetailScreen extends ConsumerStatefulWidget {
  const HelpArticleDetailScreen({
    super.key,
    required this.articleId,
    this.initialGuide,
    this.isOffline = false,
  });

  final String articleId;
  final HelpGuideItem? initialGuide;
  final bool isOffline;

  @override
  ConsumerState<HelpArticleDetailScreen> createState() =>
      _HelpArticleDetailScreenState();
}

enum _FeedbackPhase { prompt, positive, negativeForm, negativeSubmitted, error }

class _HelpArticleDetailScreenState
    extends ConsumerState<HelpArticleDetailScreen> {
  static const String _langPrefKey = 'healora_app_language';
  static const List<String> _improveOptions = [
    'Instructions were unclear.',
    'Information is outdated.',
    "My issue wasn't covered.",
    "The steps didn't work.",
    'Other.',
  ];

  final ScrollController _scrollController = ScrollController();
  final TextEditingController _commentController = TextEditingController();

  final GlobalKey _beforeBeginKey = GlobalKey();
  final GlobalKey _stepsKey = GlobalKey();
  final GlobalKey _troubleKey = GlobalKey();
  final List<GlobalKey> _stepKeys = [];

  HelpGuideItem? _guide;
  bool _isLoading = true;
  String? _loadError;
  String _language = 'English';
  double _readingProgress = 0.08;
  bool _tocExpanded = false;
  int? _expandedTroubleIndex = 0;

  _FeedbackPhase _feedbackPhase = _FeedbackPhase.prompt;
  final Set<String> _selectedReasons = {};

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _commentController.addListener(() {
      if (mounted) setState(() {});
    });
    _loadArticle();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _commentController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    if (pos.maxScrollExtent <= 0) {
      if (_readingProgress != 1.0) {
        setState(() => _readingProgress = 1.0);
      }
      return;
    }
    final next = (pos.pixels / pos.maxScrollExtent).clamp(0.05, 1.0);
    if ((next - _readingProgress).abs() >= 0.02) {
      setState(() => _readingProgress = next);
    }
  }

  Future<void> _loadArticle() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString(_langPrefKey) ?? 'English';
      var resolved =
          widget.initialGuide ?? HelpCentreCatalog.guideById(widget.articleId);
      if (resolved == null && !kUseMockData) {
        try {
          resolved = await ref
              .read(phase3ApiServiceProvider)
              .fetchSupportArticleDetail(widget.articleId);
        } catch (_) {}
      }
      var savedFeedback = resolved == null
          ? null
          : await loadArticleFeedbackLocally(resolved.id);
      if (resolved != null && !kUseMockData) {
        try {
          final remoteFeedback = await ref
              .read(phase3ApiServiceProvider)
              .fetchArticleFeedback(resolved.id);
          if (remoteFeedback != null) {
            savedFeedback = remoteFeedback;
          }
        } catch (_) {}
      }
      if (!mounted) return;

      _stepKeys
        ..clear()
        ..addAll(
          List.generate(
            resolved?.steps.length ?? 0,
            (_) => GlobalKey(),
          ),
        );

      setState(() {
        _language = lang;
        _guide = resolved;
        _isLoading = false;
        if (savedFeedback != null) {
          _feedbackPhase = (savedFeedback['helpful'] == true)
              ? _FeedbackPhase.positive
              : _FeedbackPhase.negativeSubmitted;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Something went wrong while retrieving the help article.';
      });
    }
  }

  void _scrollToSection(GlobalKey key) {
    final ctx = key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
      );
    }
  }

  String _appBarTitle() {
    if (_language == 'Hindi') return 'सहायता लेख';
    if (_language == 'Telugu') return 'సహాయ కథనం';
    return 'Help Article';
  }

  Future<void> _submitPositiveFeedback() async {
    final guide = _guide;
    if (guide == null) return;
    setState(() => _feedbackPhase = _FeedbackPhase.positive);
    try {
      await saveArticleFeedbackLocally(articleId: guide.id, helpful: true);
      if (!kUseMockData) {
        try {
          await ref
              .read(phase3ApiServiceProvider)
              .submitArticleFeedback(articleId: guide.id, helpful: true);
        } catch (_) {}
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _feedbackPhase = _FeedbackPhase.error);
    }
  }

  Future<void> _submitNegativeFeedback({bool skipped = false}) async {
    final guide = _guide;
    if (guide == null) return;
    try {
      final reasons = skipped ? const <String>[] : _selectedReasons.toList();
      final comment = skipped ? '' : _commentController.text.trim();
      await saveArticleFeedbackLocally(
        articleId: guide.id,
        helpful: false,
        reasons: reasons,
        comment: comment,
      );
      if (!kUseMockData) {
        try {
          await ref.read(phase3ApiServiceProvider).submitArticleFeedback(
                articleId: guide.id,
                helpful: false,
                reasons: reasons,
                comment: comment,
              );
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => _feedbackPhase = _FeedbackPhase.negativeSubmitted);
    } catch (_) {
      if (!mounted) return;
      setState(() => _feedbackPhase = _FeedbackPhase.error);
    }
  }

  Future<void> _openShareSheet() async {
    final guide = _guide;
    if (guide == null) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Share Help Guide',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      guide.title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      guide.summary,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: subtleText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: '${guide.title}\n${guide.summary}'),
                  );
                  if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Guide summary copied to clipboard.'),
                      ),
                    );
                  }
                },
                icon: const Icon(LucideIcons.copy, size: 17),
                label: const Text('Copy Guide Summary'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _openPreviewLightbox(HelpGuideItem guide, int initialIndex) {
    final previewSteps =
        guide.steps.where((s) => s.previewKind != null).toList();
    if (previewSteps.isEmpty) return;

    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, __, ___) => _ArticlePreviewLightbox(
          previewSteps: previewSteps,
          initialIndex: initialIndex.clamp(0, previewSteps.length - 1),
        ),
      ),
    );
  }

  void _pushRoute(String route) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push(route);
    }
  }

  void _browseHelpCentre() {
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

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _ArticleTopBar(
              title: _appBarTitle(),
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              showShare: !_isLoading && _loadError == null && _guide != null,
              onBack: () => Navigator.of(context).maybePop(),
              onShare: _openShareSheet,
            ),
            if (!_isLoading && _loadError == null && _guide != null)
              LinearProgressIndicator(
                value: _readingProgress,
                minHeight: 2.5,
                backgroundColor: borderColor.withValues(alpha: 0.45),
                valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
              ),
            Expanded(
              child: _isLoading
                  ? _ArticleLoadingSkeleton(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                    )
                  : _loadError != null
                      ? _ArticleStatusEmptyState(
                          isError: true,
                          title: "Couldn't load this guide.",
                          subtitle: _loadError!,
                          primaryLabel: 'Retry',
                          secondaryLabel: 'Back to Help Centre',
                          primaryColor: primaryColor,
                          borderColor: borderColor,
                          subtleText: subtleText,
                          onPrimary: _loadArticle,
                          onSecondary: _browseHelpCentre,
                        )
                      : _guide == null
                          ? _ArticleStatusEmptyState(
                              isError: false,
                              title: 'This guide is no longer available.',
                              subtitle:
                                  'The article may have been updated, removed or replaced.',
                              primaryLabel: 'Browse Help Centre',
                              secondaryLabel: 'Search Help Articles',
                              primaryColor: primaryColor,
                              borderColor: borderColor,
                              subtleText: subtleText,
                              onPrimary: _browseHelpCentre,
                              onSecondary: () => _pushRoute('/help-centre'),
                            )
                          : isTablet
                              ? _buildTabletBody(
                                  guide: _guide!,
                                  isDark: isDark,
                                  surfaceColor: surfaceColor,
                                  borderColor: borderColor,
                                  primaryColor: primaryColor,
                                  subtleText: subtleText,
                                )
                              : _buildMobileBody(
                                  guide: _guide!,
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

  List<({String label, VoidCallback onTap})> _buildTocEntries(
    HelpGuideItem guide,
  ) {
    final entries = <({String label, VoidCallback onTap})>[];
    var idx = 1;
    if (guide.beforeYouBegin.isNotEmpty) {
      entries.add((
        label: '$idx. Before you begin',
        onTap: () => _scrollToSection(_beforeBeginKey),
      ));
      idx++;
    }
    for (var i = 0; i < guide.steps.length; i++) {
      final stepIdx = i;
      entries.add((
        label: '$idx. ${guide.steps[stepIdx].title}',
        onTap: () {
          if (stepIdx < _stepKeys.length) {
            _scrollToSection(_stepKeys[stepIdx]);
          } else {
            _scrollToSection(_stepsKey);
          }
        },
      ));
      idx++;
    }
    if (guide.troubleshooting.isNotEmpty) {
      entries.add((
        label: '$idx. Troubleshooting',
        onTap: () => _scrollToSection(_troubleKey),
      ));
    }
    return entries;
  }

  Widget _buildMobileBody({
    required HelpGuideItem guide,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final tocEntries = _buildTocEntries(guide);

    return ListView(
      controller: _scrollController,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 36),
      children: [
        ..._buildStatusBanners(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          isDark: isDark,
          subtleText: subtleText,
        ),
        _ArticleHeaderBlock(
          guide: guide,
          isDark: isDark,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        if (tocEntries.isNotEmpty) ...[
          const SizedBox(height: 16),
          _InThisArticleCard(
            entries: tocEntries,
            expanded: _tocExpanded,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onToggle: () => setState(() => _tocExpanded = !_tocExpanded),
          ),
        ],
        ..._buildMainArticleBlocks(
          guide: guide,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 18),
        if (guide.primaryActionLabel != null &&
            guide.primaryActionRoute != null) ...[
          _ReadyToGetStartedCard(
            guide: guide,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            isDark: isDark,
            subtleText: subtleText,
            onAction: _pushRoute,
          ),
          const SizedBox(height: 16),
        ],
        _ArticleFeedbackCard(
          phase: _feedbackPhase,
          selectedReasons: _selectedReasons,
          commentController: _commentController,
          improveOptions: _improveOptions,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onYes: _submitPositiveFeedback,
          onNo: () => setState(
            () => _feedbackPhase = _FeedbackPhase.negativeForm,
          ),
          onToggleReason: (reason) => setState(() {
            if (_selectedReasons.contains(reason)) {
              _selectedReasons.remove(reason);
            } else {
              _selectedReasons.add(reason);
            }
          }),
          onSubmitNegative: () => _submitNegativeFeedback(),
          onSkipNegative: () => _submitNegativeFeedback(skipped: true),
          onRetry: () => setState(() => _feedbackPhase = _FeedbackPhase.prompt),
        ),
        ..._buildRelatedBlocks(
          guide: guide,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 18),
        _ArticleStillNeedHelpCard(
          isDark: isDark,
          primaryColor: primaryColor,
          onContactSupport: () => _pushRoute('/support'),
          onBrowseHelpCentre: _browseHelpCentre,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required HelpGuideItem guide,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final tocEntries = _buildTocEntries(guide);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 7,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._buildStatusBanners(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      isDark: isDark,
                      subtleText: subtleText,
                    ),
                    _ArticleHeaderBlock(
                      guide: guide,
                      isDark: isDark,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      showInlineMetaBesideBadge: true,
                    ),
                    ..._buildMainArticleBlocks(
                      guide: guide,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 18),
                    _ArticleFeedbackCard(
                      phase: _feedbackPhase,
                      selectedReasons: _selectedReasons,
                      commentController: _commentController,
                      improveOptions: _improveOptions,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onYes: _submitPositiveFeedback,
                      onNo: () => setState(
                        () => _feedbackPhase = _FeedbackPhase.negativeForm,
                      ),
                      onToggleReason: (reason) => setState(() {
                        if (_selectedReasons.contains(reason)) {
                          _selectedReasons.remove(reason);
                        } else {
                          _selectedReasons.add(reason);
                        }
                      }),
                      onSubmitNegative: () => _submitNegativeFeedback(),
                      onSkipNegative: () =>
                          _submitNegativeFeedback(skipped: true),
                      onRetry: () => setState(
                        () => _feedbackPhase = _FeedbackPhase.prompt,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              SizedBox(
                width: 300,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (tocEntries.isNotEmpty) ...[
                      _InThisArticleCard(
                        entries: tocEntries,
                        expanded: true,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onToggle: () {},
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (guide.primaryActionLabel != null &&
                        guide.primaryActionRoute != null) ...[
                      _ReadyToGetStartedCard(
                        guide: guide,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        isDark: isDark,
                        subtleText: subtleText,
                        onAction: _pushRoute,
                      ),
                      const SizedBox(height: 16),
                    ],
                    ..._buildRelatedQuestionsOnly(
                      guide: guide,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 16),
                    _ArticleStillNeedHelpCard(
                      isDark: isDark,
                      primaryColor: primaryColor,
                      onContactSupport: () => _pushRoute('/support'),
                      onBrowseHelpCentre: _browseHelpCentre,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildStatusBanners({
    required Color surfaceColor,
    required Color borderColor,
    required bool isDark,
    required Color subtleText,
  }) {
    final banners = <Widget>[];
    if (widget.isOffline) {
      banners.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              const Icon(
                LucideIcons.wifiOff,
                size: 17,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  "You're offline. Showing a saved version of this guide.",
                  style: TextStyle(fontSize: 12.5, color: subtleText),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (_language == 'Hindi' || _language == 'Telugu') {
      banners.add(
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2B2416) : const Color(0xFFFFF8EC),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                LucideIcons.languages,
                size: 16,
                color: Color(0xFFD97706),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'This guide is currently displayed in English because a $_language translation is not yet available.',
                  style: TextStyle(fontSize: 12, color: subtleText, height: 1.3),
                ),
              ),
            ],
          ),
        ),
      );
    }
    return banners;
  }

  List<Widget> _buildMainArticleBlocks({
    required HelpGuideItem guide,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final blocks = <Widget>[];

    if (guide.beforeYouBegin.isNotEmpty) {
      blocks.addAll([
        const SizedBox(height: 16),
        Container(
          key: _beforeBeginKey,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Before you begin',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              for (var i = 0; i < guide.beforeYouBegin.length; i++) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        LucideIcons.circleCheck,
                        size: 15,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        guide.beforeYouBegin[i],
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subtleText,
                          height: 1.38,
                        ),
                      ),
                    ),
                  ],
                ),
                if (i < guide.beforeYouBegin.length - 1)
                  const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ]);
    }

    if (guide.steps.isNotEmpty) {
      var previewCursor = 0;
      blocks.addAll([
        const SizedBox(height: 18),
        Text(
          'Step-by-step instructions',
          key: _stepsKey,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < guide.steps.length; i++) ...[
          Builder(
            builder: (context) {
              final step = guide.steps[i];
              final previewIdx = step.previewKind != null ? previewCursor++ : 0;
              return Padding(
                key: i < _stepKeys.length ? _stepKeys[i] : null,
                padding: EdgeInsets.only(
                  bottom: i == guide.steps.length - 1 ? 0 : 14,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            step.title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            step.description,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                              height: 1.4,
                            ),
                          ),
                          if (step.previewKind != null) ...[
                            const SizedBox(height: 10),
                            _InlineLoginPreviewCard(
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              primaryColor: primaryColor,
                              subtleText: subtleText,
                              onTap: () =>
                                  _openPreviewLightbox(guide, previewIdx),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ]);
    } else {
      blocks.addAll([
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            guide.body,
            style: TextStyle(fontSize: 13, color: subtleText, height: 1.5),
          ),
        ),
      ]);
    }

    for (final callout in guide.callouts) {
      blocks.addAll([
        const SizedBox(height: 12),
        _ArticleCalloutCard(
          callout: callout,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
      ]);
    }

    if (guide.troubleshooting.isNotEmpty) {
      blocks.addAll([
        const SizedBox(height: 18),
        Text(
          'Having trouble?',
          key: _troubleKey,
          style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              for (var i = 0; i < guide.troubleshooting.length; i++) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() {
                    _expandedTroubleIndex =
                        _expandedTroubleIndex == i ? null : i;
                  }),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                guide.troubleshooting[i].question,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(
                              _expandedTroubleIndex == i
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 20,
                              color: subtleText,
                            ),
                          ],
                        ),
                        if (_expandedTroubleIndex == i) ...[
                          const SizedBox(height: 8),
                          Text(
                            guide.troubleshooting[i].answer,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (i < guide.troubleshooting.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
      ]);
    }

    return blocks;
  }

  List<Widget> _buildRelatedQuestionsOnly({
    required HelpGuideItem guide,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
  }) {
    final relatedFaqs = guide.relatedFaqIds
        .map(HelpCentreCatalog.faqById)
        .whereType<HelpFaqEntry>()
        .toList();
    if (relatedFaqs.isEmpty) return const [];

    return [
      const Text(
        'Related Questions',
        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 8),
      Container(
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            for (var i = 0; i < relatedFaqs.length; i++) ...[
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _pushRoute('/faqs?faq=${relatedFaqs[i].id}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          relatedFaqs[i].question,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: subtleText,
                      ),
                    ],
                  ),
                ),
              ),
              if (i < relatedFaqs.length - 1)
                Divider(height: 1, color: borderColor),
            ],
          ],
        ),
      ),
    ];
  }

  List<Widget> _buildRelatedBlocks({
    required HelpGuideItem guide,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final relatedGuides = guide.relatedGuideIds
        .map(HelpCentreCatalog.guideById)
        .whereType<HelpGuideItem>()
        .toList();

    final list = <Widget>[];
    final questions = _buildRelatedQuestionsOnly(
      guide: guide,
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      subtleText: subtleText,
    );
    if (questions.isNotEmpty) {
      list.add(const SizedBox(height: 18));
      list.addAll(questions);
    }

    if (relatedGuides.isNotEmpty) {
      list.addAll([
        const SizedBox(height: 18),
        const Text(
          'Related Guides',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < relatedGuides.length; i++) ...[
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _pushRoute('/help-article/${relatedGuides[i].id}'),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              relatedGuides[i].topicLabel,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: primaryColor,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              relatedGuides[i].readTime,
                              style: TextStyle(
                                fontSize: 11,
                                color: subtleText,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          relatedGuides[i].title,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          relatedGuides[i].summary,
                          style: TextStyle(
                            fontSize: 12,
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
          if (i < relatedGuides.length - 1) const SizedBox(height: 8),
        ],
      ]);
    }

    return list;
  }
}

class _ArticleTopBar extends StatelessWidget {
  const _ArticleTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
    required this.showShare,
    required this.onBack,
    required this.onShare,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;
  final bool showShare;
  final VoidCallback onBack;
  final VoidCallback onShare;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _TopRoundedAction(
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
            if (showShare)
              _TopRoundedAction(
                icon: LucideIcons.share2,
                iconSize: 18,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onTap: onShare,
              )
            else
              const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

class _TopRoundedAction extends StatelessWidget {
  const _TopRoundedAction({
    required this.icon,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
    this.iconSize = 20,
  });

  final IconData icon;
  final double iconSize;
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
          child: Icon(icon, size: iconSize),
        ),
      ),
    );
  }
}

class _ArticleHeaderBlock extends StatelessWidget {
  const _ArticleHeaderBlock({
    required this.guide,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    this.showInlineMetaBesideBadge = false,
  });

  final HelpGuideItem guide;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final bool showInlineMetaBesideBadge;

  @override
  Widget build(BuildContext context) {
    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE0F7F2),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(LucideIcons.user, size: 12, color: primaryColor),
          const SizedBox(width: 5),
          Text(
            guide.topicLabel.toUpperCase(),
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: primaryColor,
            ),
          ),
        ],
      ),
    );

    final meta = Text(
      '${guide.readTime} · Updated ${guide.updatedAt}',
      style: TextStyle(fontSize: 11.5, color: subtleText),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showInlineMetaBesideBadge)
          Row(
            children: [
              badge,
              const SizedBox(width: 10),
              meta,
            ],
          )
        else ...[
          badge,
          const SizedBox(height: 8),
          meta,
        ],
        const SizedBox(height: 8),
        Text(
          guide.title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          guide.summary,
          style: TextStyle(fontSize: 13.5, color: subtleText, height: 1.4),
        ),
        const SizedBox(height: 14),
        _ArticleHeroIllustration(isDark: isDark, primaryColor: primaryColor),
        if (guide.introParagraphs.isNotEmpty) ...[
          const SizedBox(height: 14),
          for (var i = 0; i < guide.introParagraphs.length; i++) ...[
            Text(
              guide.introParagraphs[i],
              style: TextStyle(fontSize: 13, color: subtleText, height: 1.45),
            ),
            if (i < guide.introParagraphs.length - 1) const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _ArticleHeroIllustration extends StatelessWidget {
  const _ArticleHeroIllustration({
    required this.isDark,
    required this.primaryColor,
  });

  final bool isDark;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 120,
      width: double.infinity,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0C4840) : const Color(0xFFC9F4EA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 76,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF10242E) : Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      LucideIcons.lock,
                      size: 13,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 5,
                    width: 34,
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 5,
                    width: 24,
                    decoration: BoxDecoration(
                      color: primaryColor.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _MiniBadge(
                  icon: LucideIcons.shieldCheck,
                  isDark: isDark,
                  primaryColor: primaryColor,
                ),
                const SizedBox(height: 8),
                _MiniBadge(
                  icon: LucideIcons.mail,
                  isDark: isDark,
                  primaryColor: primaryColor,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({
    required this.icon,
    required this.isDark,
    required this.primaryColor,
  });

  final IconData icon;
  final bool isDark;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF10242E) : Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Icon(icon, size: 15, color: primaryColor),
    );
  }
}

class _InThisArticleCard extends StatelessWidget {
  const _InThisArticleCard({
    required this.entries,
    required this.expanded,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onToggle,
  });

  final List<({String label, VoidCallback onTap})> entries;
  final bool expanded;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(LucideIcons.list, size: 16, color: primaryColor),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'In this article',
                      style:
                          TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                    ),
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: borderColor),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: [
                  for (final entry in entries)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: entry.onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                entry.label,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_downward_rounded,
                              size: 14,
                              color: subtleText,
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InlineLoginPreviewCard extends StatelessWidget {
  const _InlineLoginPreviewCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  'Login screen preview',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: subtleText,
                  ),
                ),
                const Spacer(),
                Icon(LucideIcons.zoomIn, size: 14, color: subtleText),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                'alex@example.com',
                style: TextStyle(fontSize: 12, color: subtleText),
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: borderColor),
              ),
              child: Text(
                '••••••••',
                style: TextStyle(fontSize: 12, color: subtleText),
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: primaryColor),
                ),
                child: Text(
                  'Forgot Password?',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArticlePreviewLightbox extends StatefulWidget {
  const _ArticlePreviewLightbox({
    required this.previewSteps,
    required this.initialIndex,
  });

  final List<HelpArticleStep> previewSteps;
  final int initialIndex;

  @override
  State<_ArticlePreviewLightbox> createState() =>
      _ArticlePreviewLightboxState();
}

class _ArticlePreviewLightboxState extends State<_ArticlePreviewLightbox> {
  late final PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.previewSteps[_currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFF0A141E),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Material(
                    color: const Color(0xFF192634),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      '${_currentIndex + 1}/${widget.previewSteps.length}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: widget.previewSteps.length,
                onPageChanged: (i) => setState(() => _currentIndex = i),
                itemBuilder: (context, index) => Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 3.0,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: const Text(
                                'alex@example.com',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFE2E8F0),
                                ),
                              ),
                              child: const Text(
                                '••••••••',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  color: Color(0xFF475569),
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: AppColors.primary,
                                    width: 1.4,
                                  ),
                                ),
                                child: const Text(
                                  'Forgot Password?',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 22),
              child: Column(
                children: [
                  Text(
                    step.previewCaption ?? step.description,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Pinch or double-tap to zoom',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.65),
                      fontSize: 11.5,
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
}

class _ArticleCalloutCard extends StatelessWidget {
  const _ArticleCalloutCard({
    required this.callout,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final HelpArticleCallout callout;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    final bgColor = switch (callout.tone) {
      HelpCalloutTone.security =>
        isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
      HelpCalloutTone.important =>
        isDark ? const Color(0xFF282115) : surfaceColor,
      HelpCalloutTone.info => surfaceColor,
    };

    final cardBorder = switch (callout.tone) {
      HelpCalloutTone.security => primaryColor.withValues(alpha: 0.25),
      HelpCalloutTone.important =>
        const Color(0xFFF59E0B).withValues(alpha: 0.35),
      HelpCalloutTone.info => borderColor,
    };

    final icon = switch (callout.tone) {
      HelpCalloutTone.security => LucideIcons.shieldCheck,
      HelpCalloutTone.important => LucideIcons.triangleAlert,
      HelpCalloutTone.info => LucideIcons.info,
    };

    final iconColor = switch (callout.tone) {
      HelpCalloutTone.security => primaryColor,
      HelpCalloutTone.important => const Color(0xFFD97706),
      HelpCalloutTone.info => subtleText,
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  callout.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  callout.body,
                  style:
                      TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReadyToGetStartedCard extends StatelessWidget {
  const _ReadyToGetStartedCard({
    required this.guide,
    required this.surfaceColor,
    required this.borderColor,
    required this.isDark,
    required this.subtleText,
    required this.onAction,
  });

  final HelpGuideItem guide;
  final Color surfaceColor;
  final Color borderColor;
  final bool isDark;
  final Color subtleText;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Ready to get started?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            'Open the relevant Healora feature to continue.',
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => onAction(guide.primaryActionRoute!),
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              guide.primaryActionLabel!,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (guide.secondaryActionLabel != null &&
              guide.secondaryActionRoute != null) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => onAction(guide.secondaryActionRoute!),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                backgroundColor: isDark
                    ? AppColors.darkSurfaceAlt
                    : const Color(0xFFF8FAFC),
                side: BorderSide(color: borderColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                guide.secondaryActionLabel!,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ArticleFeedbackCard extends StatelessWidget {
  const _ArticleFeedbackCard({
    required this.phase,
    required this.selectedReasons,
    required this.commentController,
    required this.improveOptions,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onYes,
    required this.onNo,
    required this.onToggleReason,
    required this.onSubmitNegative,
    required this.onSkipNegative,
    required this.onRetry,
  });

  final _FeedbackPhase phase;
  final Set<String> selectedReasons;
  final TextEditingController commentController;
  final List<String> improveOptions;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onYes;
  final VoidCallback onNo;
  final ValueChanged<String> onToggleReason;
  final VoidCallback onSubmitNegative;
  final VoidCallback onSkipNegative;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (phase == _FeedbackPhase.error) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2D161A) : const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppColors.error.withValues(alpha: 0.35),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  LucideIcons.circleAlert,
                  size: 17,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    "Couldn't submit your feedback",
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Please check your connection and try again.',
              style: TextStyle(fontSize: 12, color: subtleText),
            ),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: onRetry,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 36),
                backgroundColor: surfaceColor,
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (phase == _FeedbackPhase.positive ||
        phase == _FeedbackPhase.negativeSubmitted) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(
              LucideIcons.circleCheck,
              size: 18,
              color: primaryColor,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Thank you for your feedback.',
                    style:
                        TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    phase == _FeedbackPhase.positive
                        ? 'You marked this article as helpful.'
                        : 'Your input helps us improve this article.',
                    style: TextStyle(fontSize: 12, color: subtleText),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (phase == _FeedbackPhase.negativeForm) {
      final showCommentBox =
          selectedReasons.contains('Other.') || selectedReasons.isNotEmpty;
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'What could we improve?',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final opt in improveOptions)
                  FilterChip(
                    selected: selectedReasons.contains(opt),
                    label: Text(
                      opt,
                      style: const TextStyle(fontSize: 12),
                    ),
                    onSelected: (_) => onToggleReason(opt),
                    selectedColor: primaryColor.withValues(alpha: 0.16),
                    checkmarkColor: primaryColor,
                    side: BorderSide(
                      color: selectedReasons.contains(opt)
                          ? primaryColor
                          : borderColor,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
              ],
            ),
            if (showCommentBox) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Text(
                    'Optional comment',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: subtleText,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${commentController.text.length}/500',
                    style: TextStyle(fontSize: 11, color: subtleText),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: commentController,
                maxLines: 3,
                maxLength: 500,
                buildCounter: (_,
                        {required currentLength,
                        required isFocused,
                        maxLength}) =>
                    null,
                style: const TextStyle(fontSize: 13),
                decoration: InputDecoration(
                  hintText: 'Share what would make this guide clearer...',
                  hintStyle: TextStyle(fontSize: 12.5, color: subtleText),
                  filled: true,
                  fillColor: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: borderColor),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Please do not include passwords, verification codes or private medical information.',
                style: TextStyle(fontSize: 11, color: subtleText),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onSubmitNegative,
                    child: const Text('Submit Feedback'),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: onSkipNegative,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  child: const Text('Skip'),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Was this article helpful?',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            'Your feedback helps improve our help content.',
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onYes,
                  icon: const Icon(LucideIcons.thumbsUp, size: 15),
                  label: const Text(
                    'Yes, helpful',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onNo,
                  icon: const Icon(LucideIcons.thumbsDown, size: 15),
                  label: const Text(
                    'No, not helpful',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ArticleStillNeedHelpCard extends StatelessWidget {
  const _ArticleStillNeedHelpCard({
    required this.isDark,
    required this.primaryColor,
    required this.onContactSupport,
    required this.onBrowseHelpCentre,
  });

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
                    const Text(
                      'Still need help?',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "If these instructions didn't solve your issue, send us a support request.",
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
              child: const Text(
                'Contact Support',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextButton(
            onPressed: onBrowseHelpCentre,
            child: Text(
              'Browse Help Centre',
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

class _ArticleLoadingSkeleton extends StatelessWidget {
  const _ArticleLoadingSkeleton({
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
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            width: 120,
            height: 22,
            decoration: BoxDecoration(
              color: shimmer,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Container(
          height: 28,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(height: 14),
        Container(
          height: 120,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(16),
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
        const SizedBox(height: 14),
        for (var i = 0; i < 3; i++) ...[
          Container(
            height: 14,
            margin: EdgeInsets.only(right: i * 36.0),
            decoration: BoxDecoration(
              color: shimmer,
              borderRadius: BorderRadius.circular(7),
            ),
          ),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _ArticleStatusEmptyState extends StatelessWidget {
  const _ArticleStatusEmptyState({
    required this.isError,
    required this.title,
    required this.subtitle,
    required this.primaryLabel,
    required this.secondaryLabel,
    required this.primaryColor,
    required this.borderColor,
    required this.subtleText,
    required this.onPrimary,
    required this.onSecondary,
  });

  final bool isError;
  final String title;
  final String subtitle;
  final String primaryLabel;
  final String secondaryLabel;
  final Color primaryColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onPrimary;
  final VoidCallback onSecondary;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: isError
                    ? AppColors.error.withValues(alpha: 0.12)
                    : primaryColor.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                isError ? LucideIcons.circleAlert : LucideIcons.bookOpen,
                size: 26,
                color: isError ? AppColors.error : primaryColor,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onPrimary,
                child: Text(primaryLabel),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onSecondary,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                child: Text(secondaryLabel),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
