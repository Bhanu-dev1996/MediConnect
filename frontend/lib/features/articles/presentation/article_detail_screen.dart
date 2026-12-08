import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class ArticleDetailScreen extends ConsumerStatefulWidget {
  const ArticleDetailScreen({
    super.key,
    required this.articleId,
  });

  final String articleId;

  @override
  ConsumerState<ArticleDetailScreen> createState() =>
      _ArticleDetailScreenState();
}

class _ArticleDetailScreenState extends ConsumerState<ArticleDetailScreen> {
  final ScrollController _scrollController = ScrollController();
  double _progress = 0;
  bool _largeText = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final max = _scrollController.position.maxScrollExtent;
    final next = max <= 0 ? 1.0 : (_scrollController.offset / max).clamp(0.0, 1.0);
    if ((next - _progress).abs() > 0.01) {
      setState(() => _progress = next);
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

    return articlesAsync.when(
      loading: () => const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      ),
      error: (_, _) => Scaffold(
        appBar: AppBar(title: const Text('Article Details')),
        body: Center(
          child: FilledButton(
            onPressed: () => ref
                .read(healthArticlesControllerProvider.notifier)
                .refresh(),
            child: const Text('Try Again'),
          ),
        ),
      ),
      data: (articles) {
        final article =
            articles.where((a) => a.id == widget.articleId).firstOrNull;
        if (article == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Article Details')),
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Article not found.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () => context.go('/articles'),
                    child: const Text('Browse Articles'),
                  ),
                ],
              ),
            ),
          );
        }

        final related = articles.where((a) => a.id != article.id).take(2).toList();
        final paragraphs = article.content
            .split('\n\n')
            .where((p) => p.trim().isNotEmpty)
            .toList();

        return Scaffold(
          body: SafeArea(
            child: Column(
              children: [
                Container(
                  color: surfaceColor,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                            child: Row(
                              children: [
                                InkWell(
                                  borderRadius: BorderRadius.circular(12),
                                  onTap: () {
                                    if (Navigator.of(context).canPop()) {
                                      Navigator.of(context).pop();
                                    } else {
                                      context.go('/articles');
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
                                    child: const Icon(
                                      Icons.arrow_back_rounded,
                                      size: 20,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    'Article Details',
                                    textAlign: TextAlign.center,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  key: const Key('articleDetailBookmarkButton'),
                                  tooltip: article.isBookmarked
                                      ? 'Remove bookmark'
                                      : 'Save bookmark',
                                  onPressed: () async {
                                    await ref
                                        .read(
                                          healthArticlesControllerProvider
                                              .notifier,
                                        )
                                        .toggleBookmark(article.id);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            article.isBookmarked
                                                ? 'Removed from saved articles.'
                                                : 'Article saved to bookmarks.',
                                          ),
                                        ),
                                      );
                                  },
                                  icon: Icon(
                                    article.isBookmarked
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    color: primaryColor,
                                  ),
                                ),
                                IconButton(
                                  key: const Key('articleDetailTextSizeButton'),
                                  tooltip: _largeText
                                      ? 'Switch to standard text size'
                                      : 'Switch to larger text size',
                                  onPressed: () =>
                                      setState(() => _largeText = !_largeText),
                                  icon: Icon(
                                    LucideIcons.type,
                                    size: 18,
                                    color: _largeText ? primaryColor : null,
                                  ),
                                ),
                                IconButton(
                                  key: const Key('articleDetailShareButton'),
                                  tooltip: 'Share article',
                                  onPressed: () {
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Sharing "${article.title}" (simulated)',
                                          ),
                                        ),
                                      );
                                  },
                                  icon: const Icon(LucideIcons.share2, size: 19),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      LinearProgressIndicator(
                        value: _progress,
                        minHeight: 2.5,
                        backgroundColor: borderColor.withValues(alpha: 0.4),
                        valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                      ),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(20, 8, 20, 0),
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
                      "You're offline. Reading cached educational article.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isWide = constraints.maxWidth >= 720;
                      return Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isWide ? 820 : 720,
                          ),
                          child: ListView(
                            controller: _scrollController,
                            padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                            children: [
                          Container(
                            constraints: const BoxConstraints(minHeight: 150),
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isDark
                                    ? const [
                                        Color(0xFF0E4D47),
                                        Color(0xFF0A3330),
                                      ]
                                    : const [
                                        AppColors.primary,
                                        Color(0xFF0F6B60),
                                      ],
                              ),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    '${article.category.toUpperCase()} • ${article.readingTimeMinutes} MIN READ',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.8,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Published ${DateFormatters.shortDate(article.publishedAt)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: Colors.white70,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          Text(
                            article.title,
                            style: textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 16,
                                backgroundColor: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer,
                                child: Text(
                                  article.authorName.isNotEmpty
                                      ? article.authorName
                                          .replaceFirst('Dr. ', '')[0]
                                      : 'H',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'By ${article.authorName}',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: primaryColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      'Healora Educational Wellness Guide',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: subtleText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: primaryColor.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  LucideIcons.info,
                                  size: 17,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'Educational Wellness Disclaimer: This content is for general health literacy and portfolio demonstration only, not medical advice.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.textSecondary,
                                      height: 1.35,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(16),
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
                                    Icon(
                                      LucideIcons.sparkles,
                                      size: 15,
                                      color: primaryColor,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Key Takeaways',
                                      style: textTheme.labelLarge?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  article.summary,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontSize: _largeText ? 16 : 14,
                                    height: 1.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          for (final p in paragraphs) ...[
                            Text(
                              p,
                              style: textTheme.bodyMedium?.copyWith(
                                fontSize: _largeText ? 17.5 : 15,
                                height: 1.65,
                              ),
                            ),
                            const SizedBox(height: 14),
                          ],
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    await ref
                                        .read(
                                          healthArticlesControllerProvider
                                              .notifier,
                                        )
                                        .toggleBookmark(article.id);
                                    if (!context.mounted) return;
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            article.isBookmarked
                                                ? 'Removed from saved articles.'
                                                : 'Article saved to bookmarks.',
                                          ),
                                        ),
                                      );
                                  },
                                  icon: Icon(
                                    article.isBookmarked
                                        ? Icons.bookmark_rounded
                                        : Icons.bookmark_border_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    article.isBookmarked
                                        ? 'Saved'
                                        : 'Save Article',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () {
                                    ScaffoldMessenger.of(context)
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Sharing "${article.title}" (simulated)',
                                          ),
                                        ),
                                      );
                                  },
                                  icon: const Icon(LucideIcons.share2, size: 17),
                                  label: const Text('Share'),
                                ),
                              ),
                            ],
                          ),
                          if (related.isNotEmpty) ...[
                            Divider(height: 32, color: borderColor),
                            Text(
                              'Related Articles',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (isWide)
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  for (var i = 0; i < related.length; i++) ...[
                                    if (i > 0) const SizedBox(width: 12),
                                    Expanded(
                                      child: Card(
                                        child: ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor: isDark
                                                ? const Color(0xFF0E3E3A)
                                                : AppColors.primaryContainer,
                                            child: Icon(
                                              LucideIcons.bookOpen,
                                              size: 17,
                                              color: primaryColor,
                                            ),
                                          ),
                                          title: Text(
                                            related[i].title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          subtitle: Text(
                                            '${related[i].category} • ${related[i].readingTimeMinutes} min read',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: subtleText,
                                            ),
                                          ),
                                          trailing: const Icon(
                                            Icons.chevron_right_rounded,
                                          ),
                                          onTap: () => context.push(
                                            '/articles/${related[i].id}',
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              )
                            else
                              for (final rel in related)
                                Card(
                                  margin: const EdgeInsets.only(bottom: 10),
                                  child: ListTile(
                                    leading: CircleAvatar(
                                      backgroundColor: isDark
                                          ? const Color(0xFF0E3E3A)
                                          : AppColors.primaryContainer,
                                      child: Icon(
                                        LucideIcons.bookOpen,
                                        size: 17,
                                        color: primaryColor,
                                      ),
                                    ),
                                    title: Text(
                                      rel.title,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${rel.category} • ${rel.readingTimeMinutes} min read',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: subtleText,
                                      ),
                                    ),
                                    trailing: const Icon(
                                      Icons.chevron_right_rounded,
                                    ),
                                    onTap: () =>
                                        context.push('/articles/${rel.id}'),
                                  ),
                                ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
              ],
            ),
          ),
        );
      },
    );
  }
}
