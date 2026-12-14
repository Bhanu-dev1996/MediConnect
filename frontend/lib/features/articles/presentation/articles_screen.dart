import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/domain/models/health_article.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class ArticlesScreen extends ConsumerStatefulWidget {
  const ArticlesScreen({super.key});

  @override
  ConsumerState<ArticlesScreen> createState() => _ArticlesScreenState();
}

class _ArticlesScreenState extends ConsumerState<ArticlesScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  String _selectedCategory = 'All';
  bool _savedOnly = false;
  int? _maxReadMinutes;

  static const _categories = [
    'All',
    'General Wellness',
    'Nutrition',
    'Fitness',
    'Mental Well-being',
    'Heart Health',
    'Sleep',
    'Preventive Care',
    'Healthy Habits',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openFilterSheet() async {
    var draftCat = _selectedCategory;
    var draftSaved = _savedOnly;
    var draftRead = _maxReadMinutes;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Filter Articles',
                          style:
                              Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        TextButton(
                          onPressed: () => setSheetState(() {
                            draftCat = 'All';
                            draftSaved = false;
                            draftRead = null;
                          }),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Category',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cat in _categories)
                          ChoiceChip(
                            label: Text(cat),
                            selected: draftCat == cat,
                            onSelected: (_) =>
                                setSheetState(() => draftCat = cat),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Reading Time',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Any'),
                          selected: draftRead == null,
                          onSelected: (_) =>
                              setSheetState(() => draftRead = null),
                        ),
                        ChoiceChip(
                          label: const Text('Quick (≤ 3 min)'),
                          selected: draftRead == 3,
                          onSelected: (_) => setSheetState(() => draftRead = 3),
                        ),
                        ChoiceChip(
                          label: const Text('≤ 5 min'),
                          selected: draftRead == 5,
                          onSelected: (_) => setSheetState(() => draftRead = 5),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    AppSwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Saved bookmarks only'),
                      value: draftSaved,
                      onChanged: (v) => setSheetState(() => draftSaved = v),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: () {
                        setState(() {
                          _selectedCategory = draftCat;
                          _savedOnly = draftSaved;
                          _maxReadMinutes = draftRead;
                        });
                        Navigator.of(sheetCtx).pop();
                      },
                      child: const Text('Apply Filters'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openArticle(HealthArticle article) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/articles/${article.id}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final articlesAsync = ref.watch(healthArticlesControllerProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 960),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Health & Wellness',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('toggleSavedArticlesButton'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => setState(() => _savedOnly = !_savedOnly),
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: _savedOnly
                                ? (isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer)
                                : surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: _savedOnly ? primaryColor : borderColor,
                            ),
                          ),
                          child: Icon(
                            _savedOnly
                                ? Icons.bookmark_rounded
                                : Icons.bookmark_border_rounded,
                            size: 20,
                            color: _savedOnly ? primaryColor : null,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A280A)
                          : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "You're offline. Showing locally cached wellness articles.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: articlesAsync.when(
                    loading: () => ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 4,
                      itemBuilder: (_, _) => Container(
                        height: 100,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                      ),
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 36,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 10),
                            const Text('Unable to load health articles.'),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () => ref
                                  .read(healthArticlesControllerProvider.notifier)
                                  .refresh(),
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (allArticles) {
                      final q = _query.trim().toLowerCase();
                      final filtered = allArticles.where((a) {
                        if (_savedOnly && !a.isBookmarked) return false;
                        if (_selectedCategory != 'All' &&
                            a.category.toLowerCase() !=
                                _selectedCategory.toLowerCase()) {
                          return false;
                        }
                        if (_maxReadMinutes != null &&
                            a.readingTimeMinutes > _maxReadMinutes!) {
                          return false;
                        }
                        if (q.isEmpty) return true;
                        return a.title.toLowerCase().contains(q) ||
                            a.summary.toLowerCase().contains(q) ||
                            a.category.toLowerCase().contains(q);
                      }).toList();

                      final featured = !_savedOnly &&
                              _query.isEmpty &&
                              _selectedCategory == 'All' &&
                              filtered.isNotEmpty
                          ? filtered.firstWhere(
                              (a) => a.isFeatured,
                              orElse: () => filtered.first,
                            )
                          : null;

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final isTablet = constraints.maxWidth >= 720;

                          return ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                            children: [
                              Text(
                                _savedOnly
                                    ? 'Saved Articles'
                                    : 'A healthier you starts here.',
                                style: textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _savedOnly
                                    ? 'Your bookmarked educational wellness reads.'
                                    : 'Curated wellness guides for everyday clarity — informational only, not medical advice.',
                                style: textTheme.bodySmall
                                    ?.copyWith(color: subtleText),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('articlesSearchField'),
                                      controller: _searchController,
                                      onChanged: (v) =>
                                          setState(() => _query = v),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Search articles, topics...',
                                        prefixIcon: const Icon(
                                          LucideIcons.search,
                                          size: 18,
                                        ),
                                        suffixIcon: _query.isNotEmpty
                                            ? IconButton(
                                                onPressed: () {
                                                  _searchController.clear();
                                                  setState(() => _query = '');
                                                },
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 18,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  InkWell(
                                    key: const Key('articlesFilterButton'),
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: _openFilterSheet,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: primaryColor,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        LucideIcons.slidersHorizontal,
                                        size: 19,
                                        color: isDark
                                            ? AppColors.darkBackground
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (final cat in _categories)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: ChoiceChip(
                                          label: Text(cat),
                                          selected: _selectedCategory == cat,
                                          onSelected: (_) => setState(
                                            () => _selectedCategory = cat,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (featured != null) ...[
                                const SizedBox(height: 16),
                                _FeaturedArticleBanner(
                                  article: featured,
                                  isDark: isDark,
                                  primaryColor: primaryColor,
                                  onRead: () => _openArticle(featured),
                                  onBookmark: () => ref
                                      .read(
                                        healthArticlesControllerProvider
                                            .notifier,
                                      )
                                      .toggleBookmark(featured.id),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? const Color(0xFF0E3E3A)
                                      : AppColors.primaryContainer,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LucideIcons.info,
                                      size: 16,
                                      color: primaryColor,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'Curated demo educational content only • No fabricated research citations.',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: primaryColor,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              Text(
                                _savedOnly
                                    ? 'Saved (${filtered.length})'
                                    : 'Articles (${filtered.length})',
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (filtered.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        _savedOnly
                                            ? Icons.bookmark_border_rounded
                                            : LucideIcons.searchX,
                                        size: 30,
                                        color: primaryColor,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        _savedOnly
                                            ? 'No saved articles yet'
                                            : 'No matching articles',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        _savedOnly
                                            ? 'Bookmark articles you want to revisit anytime.'
                                            : 'Try another topic keyword or reset filters.',
                                        textAlign: TextAlign.center,
                                        style: textTheme.bodySmall
                                            ?.copyWith(color: subtleText),
                                      ),
                                      const SizedBox(height: 12),
                                      OutlinedButton(
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {
                                            _query = '';
                                            _selectedCategory = 'All';
                                            _savedOnly = false;
                                            _maxReadMinutes = null;
                                          });
                                        },
                                        child: Text(
                                          _savedOnly
                                              ? 'Browse All Articles'
                                              : 'Clear Filters',
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              else if (isTablet)
                                for (var i = 0; i < filtered.length; i += 2) ...[
                                  if (i > 0) const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: _ArticleCardTile(
                                          article: filtered[i],
                                          isDark: isDark,
                                          primaryColor: primaryColor,
                                          borderColor: borderColor,
                                          surfaceColor: surfaceColor,
                                          subtleText: subtleText,
                                          onTap: () => _openArticle(filtered[i]),
                                          onBookmark: () => ref
                                              .read(
                                                healthArticlesControllerProvider
                                                    .notifier,
                                              )
                                              .toggleBookmark(filtered[i].id),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: i + 1 < filtered.length
                                            ? _ArticleCardTile(
                                                article: filtered[i + 1],
                                                isDark: isDark,
                                                primaryColor: primaryColor,
                                                borderColor: borderColor,
                                                surfaceColor: surfaceColor,
                                                subtleText: subtleText,
                                                onTap: () => _openArticle(
                                                  filtered[i + 1],
                                                ),
                                                onBookmark: () => ref
                                                    .read(
                                                      healthArticlesControllerProvider
                                                          .notifier,
                                                    )
                                                    .toggleBookmark(
                                                      filtered[i + 1].id,
                                                    ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                ]
                              else
                                for (final article in filtered) ...[
                                  _ArticleCardTile(
                                    article: article,
                                    isDark: isDark,
                                    primaryColor: primaryColor,
                                    borderColor: borderColor,
                                    surfaceColor: surfaceColor,
                                    subtleText: subtleText,
                                    onTap: () => _openArticle(article),
                                    onBookmark: () => ref
                                        .read(
                                          healthArticlesControllerProvider
                                              .notifier,
                                        )
                                        .toggleBookmark(article.id),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                            ],
                          );
                        },
                      );
                    },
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

class _FeaturedArticleBanner extends StatelessWidget {
  const _FeaturedArticleBanner({
    required this.article,
    required this.isDark,
    required this.primaryColor,
    required this.onRead,
    required this.onBookmark,
  });

  final HealthArticle article;
  final bool isDark;
  final Color primaryColor;
  final VoidCallback onRead;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? const [Color(0xFF0E4D47), Color(0xFF0A3330)]
              : const [AppColors.primary, Color(0xFF0F6B60)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'FEATURED • ${article.readingTimeMinutes} MIN READ',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: onBookmark,
                icon: Icon(
                  article.isBookmarked
                      ? Icons.bookmark_rounded
                      : Icons.bookmark_border_rounded,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            article.title,
            style: textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            article.summary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.primary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            onPressed: onRead,
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Read Article',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                SizedBox(width: 6),
                Icon(Icons.arrow_forward_rounded, size: 17),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ArticleCardTile extends StatelessWidget {
  const _ArticleCardTile({
    required this.article,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onTap,
    required this.onBookmark,
  });

  final HealthArticle article;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onTap;
  final VoidCallback onBookmark;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      key: Key('articleCard_${article.id}'),
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3E3A)
                        : AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    article.category,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${article.readingTimeMinutes} min read • ${DateFormatters.shortDate(article.publishedAt)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: subtleText,
                    ),
                  ),
                ),
                IconButton(
                  key: Key('bookmark_${article.id}'),
                  tooltip:
                      article.isBookmarked ? 'Remove bookmark' : 'Save article',
                  onPressed: onBookmark,
                  icon: Icon(
                    article.isBookmarked
                        ? Icons.bookmark_rounded
                        : Icons.bookmark_border_rounded,
                    color: primaryColor,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              article.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              article.summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall?.copyWith(
                color: subtleText,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
