import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/support/presentation/help_article_detail_screen.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/my_support_tickets_screen.dart';

/// Topic drill-down screen displaying articles, FAQs, and topic search.
class HelpTopicDetailScreen extends StatefulWidget {
  const HelpTopicDetailScreen({
    super.key,
    required this.topic,
    required this.onOpenContactSupport,
    required this.onOpenTickets,
  });

  final HelpTopicItem topic;
  final VoidCallback onOpenContactSupport;
  final VoidCallback onOpenTickets;

  @override
  State<HelpTopicDetailScreen> createState() => _HelpTopicDetailScreenState();
}

class _HelpTopicDetailScreenState extends State<HelpTopicDetailScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String? _expandedFaqId;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    final query = _searchCtrl.text.trim().toLowerCase();
    final topicFaqs = HelpCentreCatalog.popularFaqs.where((f) {
      final matchesTopic = f.topicId == widget.topic.id ||
          widget.topic.id == 'getting_started' ||
          widget.topic.id == 'general';
      if (query.isEmpty) return f.topicId == widget.topic.id;
      return matchesTopic &&
          ('${f.question} ${f.answer}'.toLowerCase().contains(query));
    }).toList();

    final topicGuides = HelpCentreCatalog.guides.where((g) {
      if (query.isEmpty) return g.topicId == widget.topic.id;
      return g.topicId == widget.topic.id &&
          ('${g.title} ${g.summary}'.toLowerCase().contains(query));
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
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
                        onTap: () => Navigator.of(context).maybePop(),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        widget.topic.title,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3330)
                                : const Color(0xFFE6F7F4),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            widget.topic.icon,
                            size: 20,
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
                                  Expanded(
                                    child: Text(
                                      widget.topic.title,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${widget.topic.articleCount} articles',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.topic.subtitle,
                                style:
                                    TextStyle(fontSize: 12, color: subtleText),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: 'Search in ${widget.topic.title}...',
                      filled: true,
                      fillColor: surfaceColor,
                      prefixIcon: const Icon(LucideIcons.search, size: 18),
                      suffixIcon: _searchCtrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() {});
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (topicGuides.isNotEmpty) ...[
                    const Text(
                      'Guides',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    for (final guide in topicGuides) ...[
                      Material(
                        color: surfaceColor,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                          side: BorderSide(color: borderColor),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () => showHelpGuideReaderSheet(context, guide),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        guide.title,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        guide.summary,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: subtleText,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    const SizedBox(height: 10),
                  ],
                  if (topicFaqs.isNotEmpty) ...[
                    const Text(
                      'Popular Questions',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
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
                          for (var i = 0; i < topicFaqs.length; i++) ...[
                            Builder(
                              builder: (context) {
                                final faq = topicFaqs[i];
                                final expanded = _expandedFaqId == faq.id;
                                return InkWell(
                                  onTap: () => setState(
                                    () => _expandedFaqId =
                                        expanded ? null : faq.id,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                                  ? Icons
                                                      .keyboard_arrow_up_rounded
                                                  : Icons
                                                      .keyboard_arrow_down_rounded,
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
                                              onTap: () => context
                                                  .push(faq.actionRoute!),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Text(
                                                    faq.actionLabel!,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight:
                                                          FontWeight.w700,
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
                            if (i != topicFaqs.length - 1)
                              Divider(height: 1, color: borderColor),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                  ],
                  if (topicGuides.isEmpty && topicFaqs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(
                        'No help articles match your filter in ${widget.topic.title}.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 13, color: subtleText),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E2C29)
                          : const Color(0xFFE6F7F4),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF194B46)
                            : const Color(0xFFB8EAE2),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Still need help?',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          "Couldn't find the answer you were looking for? Send us a support request.",
                          style: TextStyle(fontSize: 12, color: subtleText),
                        ),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: widget.onOpenContactSupport,
                          child: const Text('Contact Support'),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: widget.onOpenTickets,
                          child: const Text('View My Tickets'),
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
    );
  }
}

/// Opens the dedicated Help Article detail screen for [guide].
Future<void> showHelpGuideReaderSheet(
  BuildContext context,
  HelpGuideItem guide,
) async {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    await router.push('/help-article/${guide.id}');
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => HelpArticleDetailScreen(
        articleId: guide.id,
        initialGuide: guide,
      ),
    ),
  );
}

/// Opens the dedicated [MySupportTicketsScreen] hub.
Future<void> showMySupportTicketsSheet(
  BuildContext context, {
  required List<RecentSupportRequest> tickets,
  required VoidCallback onContactSupport,
}) async {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    await router.push('/support-tickets');
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const MySupportTicketsScreen(),
    ),
  );
}
