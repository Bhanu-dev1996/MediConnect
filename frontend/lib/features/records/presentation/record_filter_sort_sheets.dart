import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

enum RecordDatePreset {
  anyTime('Any Time'),
  last7Days('Last 7 Days'),
  last30Days('Last 30 Days'),
  last90Days('Last 90 Days'),
  thisYear('This Year'),
  customRange('Custom Range');

  const RecordDatePreset(this.label);
  final String label;
}

enum RecordSortOption {
  relevant(
    'Most Relevant',
    'Show records that best match your search.',
  ),
  newest(
    'Newest Record Date',
    'Most recent medical documents first.',
  ),
  oldest(
    'Oldest Record Date',
    'Earliest medical documents first.',
  ),
  recentlyAdded(
    'Recently Added',
    'Most recently uploaded records first.',
  ),
  titleAsc(
    'Title A–Z',
    'Sort document titles alphabetically.',
  ),
  titleDesc(
    'Title Z–A',
    'Sort document titles in reverse alphabetical order.',
  );

  const RecordSortOption(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

class RecordCollectionFilter {
  const RecordCollectionFilter({
    this.categories = const {},
    this.datePreset = RecordDatePreset.anyTime,
    this.customDateRange,
    this.fileTypeGroup,
    this.doctor,
    this.facility,
    this.hasAttachmentOnly = false,
  });

  final Set<RecordCategory> categories;
  final RecordDatePreset datePreset;
  final DateTimeRange? customDateRange;
  final String? fileTypeGroup; // 'PDF' | 'IMAGE' | 'NOTE'
  final String? doctor;
  final String? facility;
  final bool hasAttachmentOnly;

  int get activeCount {
    var count = categories.length;
    if (datePreset != RecordDatePreset.anyTime) count += 1;
    if (fileTypeGroup != null) count += 1;
    if (doctor != null) count += 1;
    if (facility != null) count += 1;
    if (hasAttachmentOnly) count += 1;
    return count;
  }

  RecordCollectionFilter copyWith({
    Set<RecordCategory>? categories,
    RecordDatePreset? datePreset,
    DateTimeRange? customDateRange,
    bool clearCustomDateRange = false,
    String? fileTypeGroup,
    bool clearFileTypeGroup = false,
    String? doctor,
    bool clearDoctor = false,
    String? facility,
    bool clearFacility = false,
    bool? hasAttachmentOnly,
  }) {
    return RecordCollectionFilter(
      categories: categories ?? this.categories,
      datePreset: datePreset ?? this.datePreset,
      customDateRange: clearCustomDateRange
          ? null
          : (customDateRange ?? this.customDateRange),
      fileTypeGroup:
          clearFileTypeGroup ? null : (fileTypeGroup ?? this.fileTypeGroup),
      doctor: clearDoctor ? null : (doctor ?? this.doctor),
      facility: clearFacility ? null : (facility ?? this.facility),
      hasAttachmentOnly: hasAttachmentOnly ?? this.hasAttachmentOnly,
    );
  }

  bool matchesRecord(MedicalRecord r, String query) {
    if (categories.isNotEmpty && !categories.contains(r.category)) {
      return false;
    }

    final now = DateTime.now();
    final recordDay =
        DateTime(r.recordedDate.year, r.recordedDate.month, r.recordedDate.day);
    final today = DateTime(now.year, now.month, now.day);

    switch (datePreset) {
      case RecordDatePreset.anyTime:
        break;
      case RecordDatePreset.last7Days:
        if (recordDay.isBefore(today.subtract(const Duration(days: 7)))) {
          return false;
        }
      case RecordDatePreset.last30Days:
        if (recordDay.isBefore(today.subtract(const Duration(days: 30)))) {
          return false;
        }
      case RecordDatePreset.last90Days:
        if (recordDay.isBefore(today.subtract(const Duration(days: 90)))) {
          return false;
        }
      case RecordDatePreset.thisYear:
        if (r.recordedDate.year != now.year) return false;
      case RecordDatePreset.customRange:
        if (customDateRange != null) {
          final start = DateTime(
            customDateRange!.start.year,
            customDateRange!.start.month,
            customDateRange!.start.day,
          );
          final end = DateTime(
            customDateRange!.end.year,
            customDateRange!.end.month,
            customDateRange!.end.day,
          );
          if (recordDay.isBefore(start) || recordDay.isAfter(end)) {
            return false;
          }
        }
    }

    if (fileTypeGroup == 'PDF' && recordFileTypeLabel(r) != 'PDF') {
      return false;
    }
    if (fileTypeGroup == 'IMAGE' &&
        !const {'JPG', 'PNG'}.contains(recordFileTypeLabel(r))) {
      return false;
    }
    if (fileTypeGroup == 'NOTE' && recordFileTypeLabel(r) != 'NOTE') {
      return false;
    }
    if (doctor != null && r.providerName != doctor) return false;
    if (facility != null && r.facilityName != facility) return false;
    if (hasAttachmentOnly &&
        (r.attachmentLabel == null || r.attachmentLabel!.trim().isEmpty)) {
      return false;
    }

    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return r.title.toLowerCase().contains(q) ||
        r.category.label.toLowerCase().contains(q) ||
        r.providerName.toLowerCase().contains(q) ||
        r.facilityName.toLowerCase().contains(q) ||
        (r.attachmentLabel ?? '').toLowerCase().contains(q) ||
        r.summary.toLowerCase().contains(q);
  }
}

List<MedicalRecord> applyRecordFilterAndSort(
  List<MedicalRecord> records, {
  required RecordCollectionFilter filter,
  required RecordSortOption sortOrder,
  String query = '',
}) {
  final q = query.trim().toLowerCase();
  final filtered = records.where((r) => filter.matchesRecord(r, query)).toList();

  switch (sortOrder) {
    case RecordSortOption.relevant:
      if (q.isNotEmpty) {
        filtered.sort((a, b) {
          final aTitle = a.title.toLowerCase().contains(q) ? 0 : 1;
          final bTitle = b.title.toLowerCase().contains(q) ? 0 : 1;
          if (aTitle != bTitle) return aTitle.compareTo(bTitle);
          return b.recordedDate.compareTo(a.recordedDate);
        });
      } else {
        filtered.sort((a, b) => b.recordedDate.compareTo(a.recordedDate));
      }
    case RecordSortOption.newest:
    case RecordSortOption.recentlyAdded:
      filtered.sort((a, b) => b.recordedDate.compareTo(a.recordedDate));
    case RecordSortOption.oldest:
      filtered.sort((a, b) => a.recordedDate.compareTo(b.recordedDate));
    case RecordSortOption.titleAsc:
      filtered.sort(
        (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      );
    case RecordSortOption.titleDesc:
      filtered.sort(
        (a, b) => b.title.toLowerCase().compareTo(a.title.toLowerCase()),
      );
  }
  return filtered;
}

Future<RecordCollectionFilter?> showRecordFiltersSheet(
  BuildContext context, {
  required RecordCollectionFilter initialFilter,
  required List<MedicalRecord> allRecords,
  required String currentQuery,
  bool isOffline = false,
}) async {
  var draft = initialFilter;
  var advancedExpanded = initialFilter.doctor != null ||
      initialFilter.facility != null ||
      initialFilter.hasAttachmentOnly;

  final doctors = {
    for (final r in allRecords)
      if (r.providerName.trim().isNotEmpty) r.providerName.trim(),
  }.toList()
    ..sort();
  final facilities = {
    for (final r in allRecords)
      if (r.facilityName.trim().isNotEmpty) r.facilityName.trim(),
  }.toList()
    ..sort();

  final isTablet = MediaQuery.sizeOf(context).width >= 768;

  Widget buildContent(
    BuildContext ctx,
    StateSetter setModalState,
  ) {
    final isDark = Theme.of(ctx).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final surfaceAlt =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC);
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(ctx).textTheme;
    final largeScale = MediaQuery.textScalerOf(ctx).scale(1.0) >= 1.2;

    final matchCount = allRecords
        .where((r) => draft.matchesRecord(r, currentQuery))
        .length;

    final allCatsSelected =
        draft.categories.length == browseDocumentCategories.length;

    Widget buildCategoryGrid() {
      final cols = (largeScale || isTablet) ? 1 : 2;
      if (cols == 1) {
        return Column(
          children: [
            for (final cat in browseDocumentCategories) ...[
              _FilterCategoryOptionTile(
                category: cat,
                selected: draft.categories.contains(cat),
                onTap: () {
                  final next = {...draft.categories};
                  if (!next.add(cat)) next.remove(cat);
                  setModalState(() => draft = draft.copyWith(categories: next));
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        );
      }

      return Column(
        children: [
          for (int i = 0; i < browseDocumentCategories.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 8),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _FilterCategoryOptionTile(
                      category: browseDocumentCategories[i],
                      selected: draft.categories
                          .contains(browseDocumentCategories[i]),
                      onTap: () {
                        final cat = browseDocumentCategories[i];
                        final next = {...draft.categories};
                        if (!next.add(cat)) next.remove(cat);
                        setModalState(
                          () => draft = draft.copyWith(categories: next),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: i + 1 < browseDocumentCategories.length
                        ? _FilterCategoryOptionTile(
                            category: browseDocumentCategories[i + 1],
                            selected: draft.categories
                                .contains(browseDocumentCategories[i + 1]),
                            onTap: () {
                              final cat = browseDocumentCategories[i + 1];
                              final next = {...draft.categories};
                              if (!next.add(cat)) next.remove(cat);
                              setModalState(
                                () => draft = draft.copyWith(categories: next),
                              );
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    }

    final categorySection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Record Category',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: () {
                setModalState(() {
                  draft = draft.copyWith(
                    categories: allCatsSelected
                        ? <RecordCategory>{}
                        : browseDocumentCategories.toSet(),
                  );
                });
              },
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                minimumSize: const Size(0, 28),
              ),
              child: Text(
                draft.categories.isNotEmpty ? 'Clear Selection' : 'Select All',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        buildCategoryGrid(),
      ],
    );

    final dateSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Record Date',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in RecordDatePreset.values)
              ChoiceChip(
                label: Text(
                  preset == RecordDatePreset.customRange &&
                          draft.datePreset == RecordDatePreset.customRange &&
                          draft.customDateRange != null
                      ? '${DateFormat('dd MMM').format(draft.customDateRange!.start)} – ${DateFormat('dd MMM').format(draft.customDateRange!.end)}'
                      : preset.label,
                ),
                selected: draft.datePreset == preset,
                onSelected: (_) async {
                  if (preset == RecordDatePreset.customRange) {
                    final range = await showRecordDateRangeDialog(
                      ctx,
                      initialRange: draft.customDateRange,
                    );
                    if (range != null) {
                      setModalState(() {
                        draft = draft.copyWith(
                          datePreset: RecordDatePreset.customRange,
                          customDateRange: range,
                        );
                      });
                    }
                  } else {
                    setModalState(() {
                      draft = draft.copyWith(
                        datePreset: preset,
                        clearCustomDateRange: true,
                      );
                    });
                  }
                },
              ),
          ],
        ),
      ],
    );

    final fileTypeSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'File Type',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All Types'),
              selected: draft.fileTypeGroup == null,
              onSelected: (_) => setModalState(
                () => draft = draft.copyWith(clearFileTypeGroup: true),
              ),
            ),
            ChoiceChip(
              label: const Text('PDF'),
              selected: draft.fileTypeGroup == 'PDF',
              onSelected: (_) => setModalState(
                () => draft = draft.copyWith(
                  fileTypeGroup: draft.fileTypeGroup == 'PDF' ? null : 'PDF',
                  clearFileTypeGroup: draft.fileTypeGroup == 'PDF',
                ),
              ),
            ),
            ChoiceChip(
              label: const Text('JPG / PNG'),
              selected: draft.fileTypeGroup == 'IMAGE',
              onSelected: (_) => setModalState(
                () => draft = draft.copyWith(
                  fileTypeGroup:
                      draft.fileTypeGroup == 'IMAGE' ? null : 'IMAGE',
                  clearFileTypeGroup: draft.fileTypeGroup == 'IMAGE',
                ),
              ),
            ),
            ChoiceChip(
              label: const Text('Clinical Note'),
              selected: draft.fileTypeGroup == 'NOTE',
              onSelected: (_) => setModalState(
                () => draft = draft.copyWith(
                  fileTypeGroup: draft.fileTypeGroup == 'NOTE' ? null : 'NOTE',
                  clearFileTypeGroup: draft.fileTypeGroup == 'NOTE',
                ),
              ),
            ),
          ],
        ),
      ],
    );

    final advancedSection = Container(
      decoration: BoxDecoration(
        color: surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: () =>
                setModalState(() => advancedExpanded = !advancedExpanded),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Advanced Options (Doctor, Facility & Attachments)',
                      style: textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    advancedExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
          if (advancedExpanded) ...[
            Divider(height: 1, color: borderColor),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _PickerRowTile(
                    icon: LucideIcons.stethoscope,
                    label: 'Doctor / Clinician',
                    value: draft.doctor ?? 'All Doctors',
                    onTap: () async {
                      final picked = await _showSearchablePickerSheet(
                        ctx,
                        title: 'Select Doctor',
                        searchHint: 'Search your doctors',
                        allOptionLabel: 'All Doctors',
                        options: doctors,
                        selectedValue: draft.doctor,
                        icon: LucideIcons.stethoscope,
                      );
                      if (picked != null) {
                        setModalState(() {
                          draft = draft.copyWith(
                            doctor: picked.isEmpty ? null : picked,
                            clearDoctor: picked.isEmpty,
                          );
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  _PickerRowTile(
                    icon: LucideIcons.building2,
                    label: 'Healthcare Facility',
                    value: draft.facility ?? 'All Facilities',
                    onTap: () async {
                      final picked = await _showSearchablePickerSheet(
                        ctx,
                        title: 'Select Facility',
                        searchHint: 'Search healthcare facilities',
                        allOptionLabel: 'All Facilities',
                        options: facilities,
                        selectedValue: draft.facility,
                        icon: LucideIcons.building2,
                      );
                      if (picked != null) {
                        setModalState(() {
                          draft = draft.copyWith(
                            facility: picked.isEmpty ? null : picked,
                            clearFacility: picked.isEmpty,
                          );
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 6),
                  AppSwitchListTile(
                    title: const Text('Only with document attachment'),
                    value: draft.hasAttachmentOnly,
                    onChanged: (v) => setModalState(
                      () => draft = draft.copyWith(hasAttachmentOnly: v),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: isTablet
            ? BorderRadius.circular(24)
            : const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Filter Records',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        "Find exactly what you're looking for.",
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          if (isOffline)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color:
                      isDark ? const Color(0xFF31240C) : AppColors.warningBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: AppColors.warning.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.wifi_off_rounded,
                      size: 16,
                      color: AppColors.warningText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        "You're offline. Connect to apply filters.",
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          color: isDark
                              ? const Color(0xFFFDE68A)
                              : AppColors.warningText,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
              child: isTablet
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            children: [
                              categorySection,
                              const SizedBox(height: 14),
                              advancedSection,
                            ],
                          ),
                        ),
                        const SizedBox(width: 20),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              dateSection,
                              const SizedBox(height: 16),
                              fileTypeSection,
                            ],
                          ),
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        categorySection,
                        const SizedBox(height: 16),
                        dateSection,
                        const SizedBox(height: 16),
                        fileTypeSection,
                        const SizedBox(height: 16),
                        advancedSection,
                      ],
                    ),
            ),
          ),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            decoration: BoxDecoration(
              color: surfaceColor,
              border: Border(top: BorderSide(color: borderColor)),
              borderRadius: isTablet
                  ? const BorderRadius.vertical(bottom: Radius.circular(24))
                  : null,
            ),
            child: SafeArea(
              top: false,
              child: isTablet
                  ? Row(
                      children: [
                        TextButton(
                          onPressed: () => setModalState(
                            () => draft = const RecordCollectionFilter(),
                          ),
                          child: const Text('Reset Filters'),
                        ),
                        const Spacer(),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: isDark
                                ? AppColors.darkBackground
                                : Colors.white,
                            minimumSize: const Size(210, 46),
                          ),
                          onPressed: isOffline
                              ? null
                              : () => Navigator.of(ctx).pop(draft),
                          child: Text(
                            'Show $matchCount ${matchCount == 1 ? 'Record' : 'Records'}',
                          ),
                        ),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: isDark
                                ? AppColors.darkBackground
                                : Colors.white,
                            minimumSize: const Size(double.infinity, 48),
                          ),
                          onPressed: isOffline
                              ? null
                              : () => Navigator.of(ctx).pop(draft),
                          child: Text(
                            isOffline
                                ? 'Apply Filters'
                                : 'Show $matchCount ${matchCount == 1 ? 'Record' : 'Records'}',
                          ),
                        ),
                        const SizedBox(height: 4),
                        Center(
                          child: TextButton(
                            onPressed: () => setModalState(
                              () => draft = const RecordCollectionFilter(),
                            ),
                            child: const Text('Reset Filters'),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  if (isTablet) {
    return showDialog<RecordCollectionFilter>(
      context: context,
      builder: (dialogCtx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680, maxHeight: 680),
          child: StatefulBuilder(builder: buildContent),
        ),
      ),
    );
  }

  return showModalBottomSheet<RecordCollectionFilter>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetCtx) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.88,
      ),
      child: StatefulBuilder(builder: buildContent),
    ),
  );
}

Future<DateTimeRange?> showRecordDateRangeDialog(
  BuildContext context, {
  DateTimeRange? initialRange,
}) async {
  final now = DateTime.now();
  var month = DateTime(
    initialRange?.start.year ?? now.year,
    initialRange?.start.month ?? now.month,
  );
  DateTime? startDate = initialRange?.start;
  DateTime? endDate = initialRange?.end;
  String? errorMessage;

  return showDialog<DateTimeRange>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(ctx).textTheme;

        final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
        final firstWeekday = DateTime(month.year, month.month, 1).weekday % 7;

        bool isSameDay(DateTime a, DateTime b) =>
            a.year == b.year && a.month == b.month && a.day == b.day;

        void onTapDay(DateTime day) {
          setDialogState(() {
            errorMessage = null;
            if (startDate == null || (startDate != null && endDate != null)) {
              startDate = day;
              endDate = null;
            } else {
              if (day.isBefore(startDate!)) {
                errorMessage =
                    'End date cannot precede start date. Please select a valid range.';
              } else {
                endDate = day;
              }
            }
          });
        }

        final canConfirm =
            startDate != null && endDate != null && errorMessage == null;

        return Dialog(
          backgroundColor: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          insetPadding: const EdgeInsets.symmetric(horizontal: 20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Select Date Range',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          setDialogState(() {
                            startDate = null;
                            endDate = null;
                            errorMessage = null;
                          });
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        onPressed: () => setDialogState(
                          () => month = DateTime(month.year, month.month - 1),
                        ),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Text(
                        DateFormat('MMMM yyyy').format(month),
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      IconButton(
                        onPressed: () => setDialogState(
                          () => month = DateTime(month.year, month.month + 1),
                        ),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (final d in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                        Expanded(
                          child: Center(
                            child: Text(
                              d,
                              style: textTheme.labelSmall?.copyWith(
                                color: subtleText,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 2,
                    ),
                    itemCount: firstWeekday + daysInMonth,
                    itemBuilder: (_, idx) {
                      if (idx < firstWeekday) return const SizedBox.shrink();
                      final dayNum = idx - firstWeekday + 1;
                      final date = DateTime(month.year, month.month, dayNum);
                      final isStart =
                          startDate != null && isSameDay(date, startDate!);
                      final isEnd =
                          endDate != null && isSameDay(date, endDate!);
                      final isBetween = startDate != null &&
                          endDate != null &&
                          date.isAfter(startDate!) &&
                          date.isBefore(endDate!);

                      return InkWell(
                        onTap: () => onTapDay(date),
                        borderRadius: BorderRadius.circular(999),
                        child: Container(
                          decoration: BoxDecoration(
                            color: (isStart || isEnd)
                                ? primaryColor
                                : isBetween
                                    ? (isDark
                                        ? const Color(0xFF103132)
                                        : const Color(0xFFCCFBF1))
                                    : null,
                            shape: (isStart || isEnd)
                                ? BoxShape.circle
                                : BoxShape.rectangle,
                            borderRadius: isBetween
                                ? BorderRadius.circular(8)
                                : null,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '$dayNum',
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: (isStart || isEnd || isBetween)
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: (isStart || isEnd)
                                  ? (isDark
                                      ? AppColors.darkBackground
                                      : Colors.white)
                                  : isBetween
                                      ? primaryColor
                                      : null,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color:
                            isDark ? const Color(0xFF33181A) : AppColors.errorBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Text(
                        errorMessage!,
                        style: textTheme.bodySmall?.copyWith(
                          color: isDark
                              ? const Color(0xFFFCA5A5)
                              : AppColors.errorText,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: borderColor),
                            minimumSize: const Size(0, 42),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: primaryColor,
                            foregroundColor: isDark
                                ? AppColors.darkBackground
                                : Colors.white,
                            minimumSize: const Size(0, 42),
                          ),
                          onPressed: canConfirm
                              ? () => Navigator.of(ctx).pop(
                                    DateTimeRange(
                                      start: startDate!,
                                      end: endDate!,
                                    ),
                                  )
                              : null,
                          child: const Text('Confirm Range'),
                        ),
                      ),
                    ],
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

Future<String?> _showSearchablePickerSheet(
  BuildContext context, {
  required String title,
  required String searchHint,
  required String allOptionLabel,
  required List<String> options,
  required String? selectedValue,
  required IconData icon,
}) {
  var current = selectedValue ?? '';
  var q = '';
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(ctx).textTheme;

        final filtered = options
            .where((o) => o.toLowerCase().contains(q.trim().toLowerCase()))
            .toList();

        Widget radioRow(String value, String label, {bool withIcon = false}) {
          final isSel = current == value;
          return InkWell(
            onTap: () => setSheetState(() => current = value),
            borderRadius: BorderRadius.circular(14),
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: isSel
                    ? (isDark
                        ? const Color(0xFF103132)
                        : const Color(0xFFF0FDFA))
                    : surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isSel ? primaryColor : borderColor,
                  width: isSel ? 1.5 : 1,
                ),
              ),
              child: Row(
                children: [
                  if (withIcon) ...[
                    Icon(icon, size: 17, color: isSel ? primaryColor : subtleText),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      label,
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                  Icon(
                    isSel
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    size: 19,
                    color: isSel ? primaryColor : subtleText,
                  ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              MediaQuery.viewInsetsOf(ctx).bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      title,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setSheetState(() {
                        current = '';
                        q = '';
                      }),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextField(
                  onChanged: (v) => setSheetState(() => q = v),
                  decoration: InputDecoration(
                    hintText: searchHint,
                    prefixIcon: const Icon(LucideIcons.search, size: 17),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      radioRow('', allOptionLabel),
                      for (final opt in filtered)
                        radioRow(opt, opt, withIcon: true),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(current),
                  child: const Text('Confirm'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<RecordSortOption?> showRecordSortSheet(
  BuildContext context, {
  required RecordSortOption currentSort,
}) {
  var draftSort = currentSort;
  return showModalBottomSheet<RecordSortOption>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(ctx).colorScheme.onSurfaceVariant;
        final textTheme = Theme.of(ctx).textTheme;

        IconData iconFor(RecordSortOption opt) => switch (opt) {
              RecordSortOption.relevant => LucideIcons.sparkles,
              RecordSortOption.newest => Icons.arrow_downward_rounded,
              RecordSortOption.oldest => Icons.arrow_upward_rounded,
              RecordSortOption.recentlyAdded => LucideIcons.clock,
              RecordSortOption.titleAsc => Icons.sort_by_alpha_rounded,
              RecordSortOption.titleDesc => Icons.sort_by_alpha_rounded,
            };

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sort Records',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Choose how your medical records are displayed.',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 14),
                for (final opt in RecordSortOption.values)
                  InkWell(
                    onTap: () => setSheetState(() => draftSort = opt),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: draftSort == opt
                            ? (isDark
                                ? const Color(0xFF103132)
                                : const Color(0xFFF0FDFA))
                            : surfaceColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: draftSort == opt ? primaryColor : borderColor,
                          width: draftSort == opt ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            iconFor(opt),
                            size: 18,
                            color: draftSort == opt ? primaryColor : subtleText,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  opt.label,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  opt.subtitle,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            draftSort == opt
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 19,
                            color: draftSort == opt ? primaryColor : subtleText,
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => Navigator.of(ctx).pop(draftSort),
                  child: const Text('Apply Sorting'),
                ),
                const SizedBox(height: 4),
                Center(
                  child: TextButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _FilterCategoryOptionTile extends StatelessWidget {
  const _FilterCategoryOptionTile({
    required this.category,
    required this.selected,
    required this.onTap,
  });

  final RecordCategory category;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final visual = recordCategoryVisual(category, isDark: isDark);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: selected
              ? (isDark ? const Color(0xFF103132) : const Color(0xFFF0FDFA))
              : surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? primaryColor : borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: visual.tint,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(visual.icon, color: visual.accent, size: 15),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                category.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      height: 1.15,
                    ),
              ),
            ),
            if (selected)
              Icon(Icons.check_circle_outline_rounded,
                  size: 16, color: primaryColor),
          ],
        ),
      ),
    );
  }
}

class _PickerRowTile extends StatelessWidget {
  const _PickerRowTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: subtleText),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11,
                        ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
          ],
        ),
      ),
    );
  }
}
