import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

class JumpToDateResult {
  const JumpToDateResult({
    this.selectedYear,
    this.selectedMonth,
    this.customRange,
    this.clearAll = false,
  });

  final int? selectedYear;
  final int? selectedMonth;
  final DateTimeRange? customRange;
  final bool clearAll;
}

class TimelineFilterSelection {
  const TimelineFilterSelection({
    this.categories = const {},
    this.fileTypes = const {},
  });

  final Set<RecordCategory> categories;
  final Set<String> fileTypes; // 'PDF', 'Images'

  bool get isEmpty => categories.isEmpty && fileTypes.isEmpty;

  int get count => categories.length + fileTypes.length;

  TimelineFilterSelection copyWith({
    Set<RecordCategory>? categories,
    Set<String>? fileTypes,
  }) {
    return TimelineFilterSelection(
      categories: categories ?? this.categories,
      fileTypes: fileTypes ?? this.fileTypes,
    );
  }
}

/// Bottom sheet for jumping to a specific Year / Month or choosing a Custom Date Range.
Future<JumpToDateResult?> showJumpToDateSheet(
  BuildContext context, {
  required List<MedicalRecord> records,
  int? initialYear,
  int? initialMonth,
  DateTimeRange? initialCustomRange,
}) {
  final yearCounts = <int, int>{};
  for (final r in records) {
    yearCounts[r.recordedDate.year] =
        (yearCounts[r.recordedDate.year] ?? 0) + 1;
  }
  final sortedYears = yearCounts.keys.toList()..sort((a, b) => b.compareTo(a));

  var draftYear = initialYear ?? (sortedYears.isNotEmpty ? sortedYears.first : null);
  var draftMonth = initialMonth;
  var customMode = initialCustomRange != null;
  var startDate = initialCustomRange?.start ??
      DateTime.now().subtract(const Duration(days: 60));
  var endDate = initialCustomRange?.end ?? DateTime.now();

  const monthNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  return showModalBottomSheet<JumpToDateResult>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final textPrimary =
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
        final muted =
            isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final accent = isDark ? AppColors.secondary : AppColors.primary;

        final monthCounts = <int, int>{};
        if (draftYear != null) {
          for (final r in records) {
            if (r.recordedDate.year == draftYear) {
              monthCounts[r.recordedDate.month] =
                  (monthCounts[r.recordedDate.month] ?? 0) + 1;
            }
          }
        }
        final sortedMonths = monthCounts.keys.toList()
          ..sort((a, b) => b.compareTo(a));

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  customMode ? 'Custom Date Range' : 'Jump to Date',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  customMode
                      ? 'Select a start and end date to filter your timeline.'
                      : 'Explore your medical records from a specific period.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 16),
                if (!customMode) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...sortedYears.map((y) {
                        final selected = draftYear == y;
                        return _TimelineChoicePill(
                          label: '$y (${yearCounts[y]})',
                          selected: selected,
                          onTap: () => setModalState(() {
                            draftYear = y;
                            draftMonth = null;
                          }),
                        );
                      }),
                      _TimelineChoicePill(
                        label: 'All Dates',
                        selected: draftYear == null,
                        onTap: () => setModalState(() {
                          draftYear = null;
                          draftMonth = null;
                        }),
                      ),
                    ],
                  ),
                  if (draftYear != null && sortedMonths.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: sortedMonths.map((m) {
                        final selected = draftMonth == m;
                        return _TimelineChoicePill(
                          label: '${monthNames[m - 1]} (${monthCounts[m]})',
                          selected: selected,
                          softFillWhenSelected: true,
                          onTap: () => setModalState(() {
                            draftMonth = selected ? null : m;
                          }),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () => setModalState(() => customMode = true),
                      style: TextButton.styleFrom(foregroundColor: accent),
                      child: const Text(
                        'Custom Date Range',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textPrimary,
                            side: BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(
                            JumpToDateResult(
                              selectedYear: draftYear,
                              selectedMonth: draftMonth,
                              clearAll: draftYear == null && draftMonth == null,
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text(
                            'View Timeline',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: _DateRangePickBox(
                          label: 'Start Date',
                          date: startDate,
                          onTap: () async {
                            final picked = await showSelectRecordDateSheet(
                              ctx,
                              initialDate: startDate,
                            );
                            if (picked != null) {
                              setModalState(() {
                                startDate = picked;
                                if (endDate.isBefore(startDate)) {
                                  endDate = startDate;
                                }
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DateRangePickBox(
                          label: 'End Date',
                          date: endDate,
                          onTap: () async {
                            final picked = await showSelectRecordDateSheet(
                              ctx,
                              initialDate: endDate,
                            );
                            if (picked != null) {
                              setModalState(() {
                                endDate = picked;
                                if (endDate.isBefore(startDate)) {
                                  startDate = endDate;
                                }
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(ctx).pop(
                            const JumpToDateResult(clearAll: true),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: textPrimary,
                            side: BorderSide(color: border),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text(
                            'Clear Date Range',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(
                            JumpToDateResult(
                              customRange: DateTimeRange(
                                start: startDate,
                                end: endDate,
                              ),
                            ),
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                            minimumSize: const Size.fromHeight(46),
                          ),
                          child: const Text(
                            'View Timeline',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Advanced Filter Timeline bottom sheet supporting multi-category and file-type filtering.
Future<TimelineFilterSelection?> showFilterTimelineSheet(
  BuildContext context, {
  required TimelineFilterSelection initial,
  required int Function(TimelineFilterSelection) countMatching,
}) {
  var draft = TimelineFilterSelection(
    categories: Set<RecordCategory>.from(initial.categories),
    fileTypes: Set<String>.from(initial.fileTypes),
  );

  return showModalBottomSheet<TimelineFilterSelection>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final textPrimary =
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final accent = isDark ? AppColors.secondary : AppColors.primary;
        final matchCount = countMatching(draft);

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Filter Timeline',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setModalState(() {
                        draft = const TimelineFilterSelection();
                      }),
                      style: TextButton.styleFrom(foregroundColor: accent),
                      child: const Text(
                        'Reset',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Categories',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: browseDocumentCategories.map((cat) {
                    final selected = draft.categories.contains(cat);
                    return _TimelineChoicePill(
                      label: cat.label,
                      selected: selected,
                      onTap: () => setModalState(() {
                        final next = Set<RecordCategory>.from(draft.categories);
                        if (selected) {
                          next.remove(cat);
                        } else {
                          next.add(cat);
                        }
                        draft = draft.copyWith(categories: next);
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                Text(
                  'File Type',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: ['PDF', 'Images'].map((ft) {
                    final selected = draft.fileTypes.contains(ft);
                    return _TimelineChoicePill(
                      label: ft,
                      selected: selected,
                      onTap: () => setModalState(() {
                        final next = Set<String>.from(draft.fileTypes);
                        if (selected) {
                          next.remove(ft);
                        } else {
                          next.add(ft);
                        }
                        draft = draft.copyWith(fileTypes: next);
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          side: BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => Navigator.of(ctx).pop(draft),
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                          minimumSize: const Size.fromHeight(46),
                        ),
                        child: Text(
                          'Apply ($matchCount)',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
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

Future<String?> showTimelineRecordOptionsSheet(
  BuildContext context, {
  required MedicalRecord record,
}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                record.title,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)}',
                style: TextStyle(fontSize: 12.5, color: muted),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: Icon(LucideIcons.eye, size: 18, color: textPrimary),
                title: Text(
                  'View Record',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('view'),
              ),
              ListTile(
                leading: Icon(LucideIcons.pencil, size: 18, color: textPrimary),
                title: Text(
                  'Edit Record',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('edit'),
              ),
              ListTile(
                leading:
                    Icon(LucideIcons.download, size: 18, color: textPrimary),
                title: Text(
                  'Download Documents',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('download'),
              ),
              ListTile(
                leading: Icon(LucideIcons.share2, size: 18, color: textPrimary),
                title: Text(
                  'Share Documents',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('share'),
              ),
              ListTile(
                leading: const Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: Color(0xFFDC2626),
                ),
                title: const Text(
                  'Delete Record',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFDC2626),
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop('delete'),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  minimumSize: const Size.fromHeight(46),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _TimelineChoicePill extends StatelessWidget {
  const _TimelineChoicePill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.softFillWhenSelected = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool softFillWhenSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    final bg = selected
        ? (softFillWhenSelected
            ? (isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE))
            : accent)
        : (isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC));
    final fg = selected
        ? (softFillWhenSelected ? accent : Colors.white)
        : textPrimary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? accent : border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: fg,
          ),
        ),
      ),
    );
  }
}

class _DateRangePickBox extends StatelessWidget {
  const _DateRangePickBox({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : const Color(0xFFF8FAFC);
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(fontSize: 11, color: muted)),
            const SizedBox(height: 4),
            Text(
              DateFormatters.shortDate(date),
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
