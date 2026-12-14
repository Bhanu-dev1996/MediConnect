import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';

enum TicketStatusTab { all, active, awaitingYou, resolved, closed }

enum TicketSortOption {
  recentlyUpdated,
  newestCreated,
  oldestCreated,
  awaitingResponseFirst,
  unreadResponsesFirst,
}

enum TicketDateRangePreset { anyTime, last7Days, last30Days, last90Days, custom }

extension TicketSortLabel on TicketSortOption {
  String get label => switch (this) {
        TicketSortOption.recentlyUpdated => 'Recently Updated',
        TicketSortOption.newestCreated => 'Newest Created',
        TicketSortOption.oldestCreated => 'Oldest Created',
        TicketSortOption.awaitingResponseFirst => 'Awaiting Your Response First',
        TicketSortOption.unreadResponsesFirst => 'Unread Responses First',
      };
}

extension TicketDateRangeLabel on TicketDateRangePreset {
  String get label => switch (this) {
        TicketDateRangePreset.anyTime => 'Any time',
        TicketDateRangePreset.last7Days => 'Last 7 days',
        TicketDateRangePreset.last30Days => 'Last 30 days',
        TicketDateRangePreset.last90Days => 'Last 90 days',
        TicketDateRangePreset.custom => 'Custom range',
      };
}

class TicketAdvancedFilters {
  const TicketAdvancedFilters({
    this.statuses = const {},
    this.categories = const {},
    this.datePreset = TicketDateRangePreset.anyTime,
    this.customStart,
    this.customEnd,
    this.unreadOnly = false,
    this.withAttachmentsOnly = false,
  });

  final Set<String> statuses;
  final Set<String> categories;
  final TicketDateRangePreset datePreset;
  final DateTime? customStart;
  final DateTime? customEnd;
  final bool unreadOnly;
  final bool withAttachmentsOnly;

  bool get isActive =>
      statuses.isNotEmpty ||
      categories.isNotEmpty ||
      datePreset != TicketDateRangePreset.anyTime ||
      unreadOnly ||
      withAttachmentsOnly;

  TicketAdvancedFilters copyWith({
    Set<String>? statuses,
    Set<String>? categories,
    TicketDateRangePreset? datePreset,
    DateTime? customStart,
    DateTime? customEnd,
    bool? unreadOnly,
    bool? withAttachmentsOnly,
    bool clearCustomDates = false,
  }) {
    return TicketAdvancedFilters(
      statuses: statuses ?? this.statuses,
      categories: categories ?? this.categories,
      datePreset: datePreset ?? this.datePreset,
      customStart: clearCustomDates ? null : (customStart ?? this.customStart),
      customEnd: clearCustomDates ? null : (customEnd ?? this.customEnd),
      unreadOnly: unreadOnly ?? this.unreadOnly,
      withAttachmentsOnly: withAttachmentsOnly ?? this.withAttachmentsOnly,
    );
  }
}

class TicketStrings {
  const TicketStrings({
    required this.appBarTitle,
    required this.heroHeading,
    required this.heroSubheading,
    required this.cardEyebrow,
    required this.cardTitle,
    required this.cardSubtitle,
    required this.activeLabel,
    required this.awaitingLabel,
    required this.completedLabel,
    required this.newRequestCta,
    required this.searchHint,
    required this.allLabel,
    required this.resolvedLabel,
    required this.closedLabel,
    required this.yourRequests,
    required this.needElseTitle,
    required this.needElseSubtitle,
    required this.helpCentre,
    required this.contactSupport,
  });

  final String appBarTitle;
  final String heroHeading;
  final String heroSubheading;
  final String cardEyebrow;
  final String cardTitle;
  final String cardSubtitle;
  final String activeLabel;
  final String awaitingLabel;
  final String completedLabel;
  final String newRequestCta;
  final String searchHint;
  final String allLabel;
  final String resolvedLabel;
  final String closedLabel;
  final String yourRequests;
  final String needElseTitle;
  final String needElseSubtitle;
  final String helpCentre;
  final String contactSupport;

  static TicketStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const TicketStrings(
        appBarTitle: 'నా సపోర్ట్ టికెట్లు',
        heroHeading: 'మేము మీ కోసం ఇక్కడ ఉన్నాము.',
        heroSubheading:
            'మీ సపోర్ట్ అభ్యర్థనలను చూడండి మరియు వాటి పురోగతిని తెలుసుకోండి.',
        cardEyebrow: 'మీ సపోర్ట్ కార్యాచరణ',
        cardTitle: 'కనెక్ట్ అయి ఉండండి.',
        cardSubtitle: 'మీ అభ్యర్థనలను ట్రాక్ చేయండి మరియు ఒకే చోట అప్‌డేట్లు పొందండి.',
        activeLabel: 'సక్రియ',
        awaitingLabel: 'మీ స్పందన',
        completedLabel: 'పూర్తయినవి',
        newRequestCta: 'కొత్త సపోర్ట్ అభ్యర్థన',
        searchHint: 'మీ టికెట్లను వెతకండి...',
        allLabel: 'అన్నీ',
        resolvedLabel: 'పరిష్కరించబడినవి',
        closedLabel: 'మూసివేయబడినవి',
        yourRequests: 'మీ అభ్యర్థనలు',
        needElseTitle: 'మరేదైనా సహాయం కావాలా?',
        needElseSubtitle: 'సహాయక మార్గదర్శకాలను చూడండి లేదా కొత్త అభ్యర్థన పంపండి.',
        helpCentre: 'హెల్ప్ సెంటర్',
        contactSupport: 'సపోర్ట్‌ను సంప్రదించండి',
      );
    }
    if (lang == 'Hindi') {
      return const TicketStrings(
        appBarTitle: 'मेरे सपोर्ट टिकट',
        heroHeading: 'हम आपके लिए यहाँ हैं।',
        heroSubheading:
            'अपने सपोर्ट अनुरोध देखें और उनकी प्रगति पर अपडेट रहें।',
        cardEyebrow: 'आपकी सहायता गतिविधि',
        cardTitle: 'जुड़े रहें।',
        cardSubtitle: 'एक ही स्थान पर अपने अनुरोधों को ट्रैक करें और अपडेट पाएं।',
        activeLabel: 'सक्रिय',
        awaitingLabel: 'आपकी प्रतीक्षा',
        completedLabel: 'पूर्ण',
        newRequestCta: 'नया सहायता अनुरोध',
        searchHint: 'अपने टिकट खोजें...',
        allLabel: 'सभी',
        resolvedLabel: 'हल किए गए',
        closedLabel: 'बंद',
        yourRequests: 'आपके अनुरोध',
        needElseTitle: 'कुछ और मदद चाहिए?',
        needElseSubtitle: 'सहायक गाइड देखें या एक और सहायता अनुरोध सबमिट करें।',
        helpCentre: 'हेल्प सेंटर',
        contactSupport: 'सपोर्ट से संपर्क करें',
      );
    }
    return const TicketStrings(
      appBarTitle: 'My Support Tickets',
      heroHeading: "We're here for you.",
      heroSubheading:
          'View your support requests and stay updated on their progress.',
      cardEyebrow: 'YOUR SUPPORT ACTIVITY',
      cardTitle: 'Stay connected.',
      cardSubtitle: 'Track your requests and get updates in one place.',
      activeLabel: 'Active',
      awaitingLabel: 'Awaiting You',
      completedLabel: 'Completed',
      newRequestCta: 'New Support Request',
      searchHint: 'Search your tickets...',
      allLabel: 'All',
      resolvedLabel: 'Resolved',
      closedLabel: 'Closed',
      yourRequests: 'Your Requests',
      needElseTitle: 'Need help with something else?',
      needElseSubtitle:
          'Browse helpful guides or submit another support request.',
      helpCentre: 'Help Centre',
      contactSupport: 'Contact Support',
    );
  }
}

Future<TicketSortOption?> showSortTicketsSheet(
  BuildContext context, {
  required TicketSortOption current,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  return showModalBottomSheet<TicketSortOption>(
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
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Sort Tickets By',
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
            for (final opt in TicketSortOption.values) ...[
              Builder(
                builder: (context) {
                  final selected = opt == current;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(sheetCtx).pop(opt),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFDFF7F2))
                            : (isDark
                                ? AppColors.darkSurfaceAlt
                                : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected
                              ? primaryColor.withValues(alpha: 0.4)
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              opt.label,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected ? primaryColor : null,
                              ),
                            ),
                          ),
                          Icon(
                            selected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: selected ? primaryColor : subtleText,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    ),
  );
}

Future<TicketAdvancedFilters?> showFilterTicketsSheet(
  BuildContext context, {
  required TicketAdvancedFilters initial,
}) async {
  const statusOptions = [
    'Open',
    'In Progress',
    'Awaiting You',
    'Resolved',
    'Closed',
  ];
  const categoryOptions = [
    'Account & Profile',
    'Login & Authentication',
    'Privacy & Security',
    'Technical Issues',
    'General Inquiry',
    'Other',
  ];

  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  var draft = TicketAdvancedFilters(
    statuses: Set<String>.from(initial.statuses),
    categories: Set<String>.from(initial.categories),
    datePreset: initial.datePreset,
    customStart: initial.customStart,
    customEnd: initial.customEnd,
    unreadOnly: initial.unreadOnly,
    withAttachmentsOnly: initial.withAttachmentsOnly,
  );

  return showModalBottomSheet<TicketAdvancedFilters>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        Widget multiChip(String label, bool selected, VoidCallback onTap) {
          return Material(
            color: selected
                ? (isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2))
                : (isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: selected ? primaryColor : borderColor,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? primaryColor : null,
                  ),
                ),
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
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
                const SizedBox(height: 10),
                Row(
                  children: [
                    TextButton(
                      onPressed: () => setSheetState(
                        () => draft = const TicketAdvancedFilters(),
                      ),
                      child: Text(
                        'Reset',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Text(
                        'Filter Support Tickets',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Ticket Status',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in statusOptions)
                      multiChip(s, draft.statuses.contains(s), () {
                        setSheetState(() {
                          final next = Set<String>.from(draft.statuses);
                          if (!next.add(s)) next.remove(s);
                          draft = draft.copyWith(statuses: next);
                        });
                      }),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Support Category',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in categoryOptions)
                      multiChip(c, draft.categories.contains(c), () {
                        setSheetState(() {
                          final next = Set<String>.from(draft.categories);
                          if (!next.add(c)) next.remove(c);
                          draft = draft.copyWith(categories: next);
                        });
                      }),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Date Range',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final preset in TicketDateRangePreset.values)
                      multiChip(
                        preset == TicketDateRangePreset.custom &&
                                draft.customStart != null &&
                                draft.customEnd != null
                            ? '${DateFormat('d MMM').format(draft.customStart!)} - ${DateFormat('d MMM').format(draft.customEnd!)}'
                            : preset.label,
                        draft.datePreset == preset,
                        () async {
                          if (preset == TicketDateRangePreset.custom) {
                            final range = await showCustomTicketDateRangeSheet(
                              ctx,
                              initialStart: draft.customStart,
                              initialEnd: draft.customEnd,
                            );
                            if (range != null) {
                              setSheetState(() {
                                draft = draft.copyWith(
                                  datePreset: TicketDateRangePreset.custom,
                                  customStart: range.start,
                                  customEnd: range.end,
                                );
                              });
                            }
                          } else {
                            setSheetState(() {
                              draft = draft.copyWith(
                                datePreset: preset,
                                clearCustomDates: true,
                              );
                            });
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                const Text(
                  'Additional Options',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: draft.unreadOnly,
                  activeColor: primaryColor,
                  title: const Text(
                    'Unread responses only',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Only show requests with new team replies',
                    style: TextStyle(fontSize: 11.5, color: subtleText),
                  ),
                  onChanged: (v) => setSheetState(
                    () => draft = draft.copyWith(unreadOnly: v == true),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: draft.withAttachmentsOnly,
                  activeColor: primaryColor,
                  title: const Text(
                    'Tickets with attachments only',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  onChanged: (v) => setSheetState(
                    () => draft =
                        draft.copyWith(withAttachmentsOnly: v == true),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            Navigator.of(sheetCtx).pop(const TicketAdvancedFilters()),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: borderColor),
                        ),
                        child: const Text('Clear All'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(sheetCtx).pop(draft),
                        child: const Text('Apply Filters'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<DateTimeRange?> showCustomTicketDateRangeSheet(
  BuildContext context, {
  DateTime? initialStart,
  DateTime? initialEnd,
}) async {
  final now = DateTime.now();
  var monthCursor = DateTime(now.year, now.month);
  DateTime? start =
      initialStart ?? DateTime(now.year, now.month, (now.day - 10).clamp(1, 28));
  DateTime? end = initialEnd ?? DateTime(now.year, now.month, now.day);

  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  return showModalBottomSheet<DateTimeRange>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final daysInMonth =
            DateUtils.getDaysInMonth(monthCursor.year, monthCursor.month);
        final firstWeekday =
            DateTime(monthCursor.year, monthCursor.month, 1).weekday % 7;
        final totalCells = ((firstWeekday + daysInMonth + 6) ~/ 7) * 7;
        const weekLabels = ['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'];

        bool isSameDay(DateTime? a, DateTime b) =>
            a != null &&
            a.year == b.year &&
            a.month == b.month &&
            a.day == b.day;

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.arrow_back, size: 20),
                    ),
                    const Expanded(
                      child: Text(
                        'Custom Date Range',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Start Date',
                              style: TextStyle(fontSize: 10.5, color: subtleText),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              start == null
                                  ? 'Select'
                                  : DateFormat('d MMM yyyy').format(start!),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'End Date',
                              style: TextStyle(fontSize: 10.5, color: subtleText),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              end == null
                                  ? 'Select'
                                  : DateFormat('d MMM yyyy').format(end!),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      DateFormat('MMMM yyyy').format(monthCursor),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => setSheetState(() {
                        monthCursor = DateTime(
                          monthCursor.year,
                          monthCursor.month - 1,
                        );
                      }),
                      icon: const Icon(Icons.chevron_left_rounded),
                    ),
                    IconButton(
                      onPressed: () => setSheetState(() {
                        monthCursor = DateTime(
                          monthCursor.year,
                          monthCursor.month + 1,
                        );
                      }),
                      icon: const Icon(Icons.chevron_right_rounded),
                    ),
                  ],
                ),
                Row(
                  children: [
                    for (final w in weekLabels)
                      Expanded(
                        child: Center(
                          child: Text(
                            w,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: subtleText,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    mainAxisSpacing: 4,
                    crossAxisSpacing: 4,
                  ),
                  itemCount: totalCells,
                  itemBuilder: (context, idx) {
                    final dayNum = idx - firstWeekday + 1;
                    if (dayNum < 1 || dayNum > daysInMonth) {
                      return const SizedBox.shrink();
                    }
                    final day =
                        DateTime(monthCursor.year, monthCursor.month, dayNum);
                    final isEdge =
                        isSameDay(start, day) || isSameDay(end, day);
                    final inRange = start != null &&
                        end != null &&
                        day.isAfter(start!) &&
                        day.isBefore(end!);

                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => setSheetState(() {
                        if (start == null || end != null) {
                          start = day;
                          end = null;
                        } else if (day.isBefore(start!)) {
                          end = start;
                          start = day;
                        } else {
                          end = day;
                        }
                      }),
                      child: Container(
                        decoration: BoxDecoration(
                          color: isEdge
                              ? primaryColor
                              : inRange
                                  ? primaryColor.withValues(alpha: 0.16)
                                  : null,
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            '$dayNum',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: isEdge
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isEdge ? Colors.white : null,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: start != null
                      ? () => Navigator.of(sheetCtx).pop(
                            DateTimeRange(
                              start: start!,
                              end: end ?? start!,
                            ),
                          )
                      : null,
                  child: const Text('Confirm Date Range'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<RecentSupportRequest?> showTicketDetailReplySheet(
  BuildContext context, {
  required RecentSupportRequest ticket,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
  final replyCtrl = TextEditingController();

  final updated = await showModalBottomSheet<RecentSupportRequest>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          12,
          18,
          18 + MediaQuery.viewInsetsOf(sheetCtx).bottom,
        ),
        child: SingleChildScrollView(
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
                  Expanded(
                    child: Text(
                      ticket.id,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(
                      ticket.unreadReplies > 0
                          ? ticket.copyWith(unreadReplies: 0)
                          : null,
                    ),
                    icon: const Icon(Icons.close_rounded, size: 20),
                  ),
                ],
              ),
              Text(
                ticket.subject,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${ticket.category}${ticket.issueType != null ? ' · ${ticket.issueType}' : ''} · ${ticket.status}',
                style: TextStyle(fontSize: 12, color: subtleText),
              ),
              if (ticket.message.isNotEmpty) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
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
                      const Text(
                        'Your request',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ticket.message,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subtleText,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (ticket.lastSnippet.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0A2E2B)
                        : const Color(0xFFD5F5EE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Healora Support · ${ticket.updatedAt}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ticket.lastSnippet,
                        style: const TextStyle(fontSize: 12.5, height: 1.4),
                      ),
                    ],
                  ),
                ),
              ],
              if (ticket.status != 'Closed') ...[
                const SizedBox(height: 14),
                TextField(
                  controller: replyCtrl,
                  maxLines: 3,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'Write a reply to support...',
                    hintStyle: TextStyle(fontSize: 12.5, color: subtleText),
                    constraints: const BoxConstraints(minHeight: 84),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    final text = replyCtrl.text.trim();
                    if (text.isEmpty) {
                      Navigator.of(sheetCtx).pop(
                        ticket.unreadReplies > 0
                            ? ticket.copyWith(unreadReplies: 0)
                            : null,
                      );
                      return;
                    }
                    Navigator.of(sheetCtx).pop(
                      ticket.copyWith(
                        status: ticket.status == 'Awaiting You'
                            ? 'In Progress'
                            : ticket.status,
                        updatedAt: 'Just now',
                        lastSnippet: 'You replied: $text',
                        unreadReplies: 0,
                        updatedEpochMs: DateTime.now().millisecondsSinceEpoch,
                      ),
                    );
                  },
                  icon: const Icon(LucideIcons.send, size: 16),
                  label: const Text('Send Reply'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
  replyCtrl.dispose();
  return updated;
}
