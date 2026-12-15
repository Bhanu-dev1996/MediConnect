import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

class RecordsHeader extends StatelessWidget {
  const RecordsHeader({
    super.key,
    required this.unreadCount,
    required this.onHistoryTap,
    required this.onNotificationsTap,
  });

  final int unreadCount;
  final VoidCallback onHistoryTap;
  final VoidCallback onNotificationsTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Medical Records',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Your health history, organized.',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        _HeaderCircleButton(
          tooltip: 'Medical History & Allergies',
          icon: LucideIcons.clipboardList,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onTap: onHistoryTap,
        ),
        const SizedBox(width: 8),
        Stack(
          clipBehavior: Clip.none,
          children: [
            _HeaderCircleButton(
              tooltip: 'Notifications',
              icon: LucideIcons.bell,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onNotificationsTap,
            ),
            if (unreadCount > 0)
              Positioned(
                right: 7,
                top: 7,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: AppColors.error,
                    shape: BoxShape.circle,
                    border: Border.all(color: surfaceColor, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.tooltip,
    required this.icon,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: surfaceColor,
            shape: BoxShape.circle,
            border: Border.all(color: borderColor),
          ),
          child: Icon(icon, size: 18),
        ),
      ),
    );
  }
}

class OfflineRecordsBanner extends StatelessWidget {
  const OfflineRecordsBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF31240C) : AppColors.warningBg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.warning.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.wifi_off_rounded,
            size: 18,
            color: AppColors.warningText,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "You're offline. Some records may be unavailable.",
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: isDark ? const Color(0xFFFDE68A) : AppColors.warningText,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class UploadStatusBannerCard extends StatelessWidget {
  const UploadStatusBannerCard({
    super.key,
    required this.banner,
    required this.onViewUpload,
    required this.onRetryUpload,
    required this.onDismiss,
  });

  final RecordUploadBannerState banner;
  final VoidCallback onViewUpload;
  final VoidCallback onRetryUpload;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final textTheme = Theme.of(context).textTheme;

    if (banner.status == RecordUploadBannerStatus.uploading) {
      final percent = (banner.progress * 100).round();
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF0FDFA),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Uploading ${banner.title}...',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$percent% uploaded${banner.sizeSummary.isEmpty ? '' : ' • ${banner.sizeSummary}'}',
                        style: textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: onViewUpload,
                  child: const Text('View Upload'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: banner.progress,
                minHeight: 5,
                backgroundColor: primaryColor.withValues(alpha: 0.16),
                color: primaryColor,
              ),
            ),
          ],
        ),
      );
    }

    if (banner.status == RecordUploadBannerStatus.failed) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF33181A) : AppColors.errorBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.error.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AppColors.error,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Upload unsuccessful',
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: isDark ? const Color(0xFFFCA5A5) : AppColors.errorText,
                    ),
                  ),
                  Text(
                    "${banner.title} couldn't be saved.",
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: isDark ? const Color(0xFFFECACA) : AppColors.errorText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 34),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              onPressed: onRetryUpload,
              child: const Text('Retry Upload'),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              onPressed: onDismiss,
              icon: const Icon(Icons.close_rounded, size: 16),
            ),
          ],
        ),
      );
    }

    return const SizedBox.shrink();
  }
}

class RecordsSearchBar extends StatelessWidget {
  const RecordsSearchBar({
    super.key,
    required this.controller,
    required this.filter,
    this.onSearchTap,
    required this.onQueryChanged,
    required this.onClearQuery,
    required this.onFilterTap,
    required this.onResetFilters,
  });

  final TextEditingController controller;
  final RecordsFilter filter;
  final VoidCallback? onSearchTap;
  final ValueChanged<String> onQueryChanged;
  final VoidCallback onClearQuery;
  final VoidCallback onFilterTap;
  final VoidCallback onResetFilters;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: TextField(
            key: const Key('recordsSearchField'),
            controller: controller,
            readOnly: onSearchTap != null,
            onTap: onSearchTap,
            onChanged: onQueryChanged,
            decoration: InputDecoration(
              hintText: 'Search your medical records',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              prefixIcon: Icon(LucideIcons.search, size: 18, color: subtleText),
              suffixIcon: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (filter.query.isNotEmpty)
                    IconButton(
                      onPressed: onClearQuery,
                      icon: const Icon(Icons.close_rounded, size: 18),
                    ),
                  IconButton(
                    tooltip: 'Filter records',
                    onPressed: onFilterTap,
                    icon: Icon(
                      LucideIcons.slidersHorizontal,
                      size: 18,
                      color: (filter.category != null ||
                              filter.timeframe != RecordsTimeframe.all ||
                              filter.hasAttachmentOnly)
                          ? primaryColor
                          : subtleText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (filter.category != null ||
            filter.timeframe != RecordsTimeframe.all ||
            filter.hasAttachmentOnly) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (filter.category != null)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(filter.category!.label),
                  onDeleted: onResetFilters,
                ),
              if (filter.timeframe != RecordsTimeframe.all)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(filter.timeframe.label),
                  onDeleted: onResetFilters,
                ),
              if (filter.hasAttachmentOnly)
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: const Text('With attachments'),
                  onDeleted: onResetFilters,
                ),
              TextButton(
                onPressed: onResetFilters,
                child: const Text('Clear all'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class DigitalHealthLockerHero extends StatelessWidget {
  const DigitalHealthLockerHero({
    super.key,
    required this.isDisabled,
    required this.onAddRecordTap,
  });

  final bool isDisabled;
  final VoidCallback onAddRecordTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF076E64), Color(0xFF0A8578)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'YOUR DIGITAL HEALTH LOCKER',
                      style: textTheme.labelSmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.78),
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'All your health records, together.',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        height: 1.18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Keep your prescriptions, reports and medical documents organized in one place.',
                      style: textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.88),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.add_rounded,
                        color: AppColors.primary,
                        size: 24,
                      ),
                    ),
                    Positioned(
                      right: 9,
                      bottom: 11,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(
                          Icons.verified_user_rounded,
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('heroAddRecordButton'),
            style: FilledButton.styleFrom(
              backgroundColor:
                  isDisabled ? Colors.white.withValues(alpha: 0.55) : Colors.white,
              foregroundColor: isDisabled
                  ? const Color(0xFF076E64).withValues(alpha: 0.6)
                  : const Color(0xFF076E64),
              minimumSize: const Size(double.infinity, 44),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: onAddRecordTap,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              'Add Medical Record',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyLockerCard extends StatelessWidget {
  const EmptyLockerCard({
    super.key,
    required this.onAddRecordTap,
    required this.onExploreCategoriesTap,
  });

  final VoidCallback onAddRecordTap;
  final VoidCallback onExploreCategoriesTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(
              LucideIcons.folderPlus,
              color: primaryColor,
              size: 26,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Your health locker starts here.',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Add your first medical document to keep your health history organized.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
              minimumSize: const Size(double.infinity, 44),
            ),
            onPressed: onAddRecordTap,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add Medical Record'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onExploreCategoriesTap,
            child: const Text('Explore Categories'),
          ),
        ],
      ),
    );
  }
}

class RecordStatsSection extends StatelessWidget {
  const RecordStatsSection({
    super.key,
    required this.totalCount,
    required this.thisMonthCount,
    required this.categoriesCount,
    required this.forceVertical,
    required this.activeTimeframe,
    required this.onTotalTap,
    required this.onThisMonthTap,
    required this.onCategoriesTap,
    required this.onInfoTap,
  });

  final int totalCount;
  final int thisMonthCount;
  final int categoriesCount;
  final bool forceVertical;
  final RecordsTimeframe activeTimeframe;
  final VoidCallback onTotalTap;
  final VoidCallback onThisMonthTap;
  final VoidCallback onCategoriesTap;
  final VoidCallback onInfoTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final largeScale = MediaQuery.textScalerOf(context).scale(1.0) >= 1.2;

    final cards = [
      _StatTileCard(
        icon: LucideIcons.folder,
        iconBg: isDark ? const Color(0xFF103132) : const Color(0xFFD1FAE5),
        iconColor: isDark ? AppColors.secondary : AppColors.primary,
        value: '$totalCount',
        label: 'Total Records',
        subLabel: 'All records',
        isActive: false,
        onTap: onTotalTap,
        onLongPress: onInfoTap,
      ),
      _StatTileCard(
        icon: LucideIcons.calendar,
        iconBg: isDark ? const Color(0xFF0F2B3A) : const Color(0xFFE0F2FE),
        iconColor: isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7),
        value: '$thisMonthCount',
        label: 'This Month',
        subLabel: 'Recently added',
        isActive: activeTimeframe == RecordsTimeframe.thisMonth,
        onTap: onThisMonthTap,
        onLongPress: onInfoTap,
      ),
      _StatTileCard(
        icon: LucideIcons.layoutGrid,
        iconBg: isDark ? const Color(0xFF12322F) : const Color(0xFFCCFBF1),
        iconColor: isDark ? const Color(0xFF2DD4BF) : const Color(0xFF0D9488),
        value: '$categoriesCount',
        label: 'Categories',
        subLabel: 'In use',
        isActive: false,
        onTap: onCategoriesTap,
        onLongPress: onInfoTap,
      ),
    ];

    if (forceVertical || largeScale) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < cards.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            cards[i],
          ],
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 10),
          Expanded(child: cards[1]),
          const SizedBox(width: 10),
          Expanded(child: cards[2]),
        ],
      ),
    );
  }
}

class _StatTileCard extends StatelessWidget {
  const _StatTileCard({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.value,
    required this.label,
    required this.subLabel,
    required this.isActive,
    required this.onTap,
    required this.onLongPress,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String value;
  final String label;
  final String subLabel;
  final bool isActive;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive ? primaryColor : borderColor,
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 17, color: iconColor),
              ),
              const SizedBox(height: 10),
              Text(
                value,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subLabel,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class QuickActionsSection extends StatelessWidget {
  const QuickActionsSection({
    super.key,
    required this.isDisabled,
    required this.showBrowseFilesCard,
    required this.onUploadTap,
    required this.onBrowseFilesTap,
    required this.onScanTap,
    required this.onTimelineTap,
    required this.onStorageTap,
  });

  final bool isDisabled;
  final bool showBrowseFilesCard;
  final VoidCallback onUploadTap;
  final VoidCallback onBrowseFilesTap;
  final VoidCallback onScanTap;
  final VoidCallback onTimelineTap;
  final VoidCallback onStorageTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Quick Actions',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        Opacity(
          opacity: isDisabled ? 0.5 : 1.0,
          child: Row(
            children: [
              Expanded(
                child: _QuickActionItem(
                  icon: LucideIcons.upload,
                  label: 'Upload',
                  isSelected: showBrowseFilesCard,
                  onTap: isDisabled ? null : onUploadTap,
                ),
              ),
              Expanded(
                child: _QuickActionItem(
                  icon: LucideIcons.scan,
                  label: 'Scan',
                  onTap: isDisabled ? null : onScanTap,
                ),
              ),
              Expanded(
                child: _QuickActionItem(
                  icon: LucideIcons.history,
                  label: 'Timeline',
                  onTap: onTimelineTap,
                ),
              ),
              Expanded(
                child: _QuickActionItem(
                  icon: LucideIcons.hardDrive,
                  label: 'Storage',
                  onTap: onStorageTap,
                ),
              ),
            ],
          ),
        ),
        if (showBrowseFilesCard && !isDisabled) ...[
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: InkWell(
              onTap: onBrowseFilesTap,
              borderRadius: BorderRadius.circular(14),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF103132)
                            : const Color(0xFFD1FAE5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        LucideIcons.folderUp,
                        color: primaryColor,
                        size: 19,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Browse Files',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Select PDF or image documents from your device',
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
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
        ],
      ],
    );
  }
}

class _QuickActionItem extends StatelessWidget {
  const _QuickActionItem({
    required this.icon,
    required this.label,
    this.isSelected = false,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final mintBg = isDark ? const Color(0xFF12322F) : const Color(0xFFE6F7F5);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: mintBg,
                borderRadius: BorderRadius.circular(14),
                border: isSelected
                    ? Border.all(color: primaryColor, width: 1.5)
                    : null,
              ),
              child: Icon(icon, size: 20, color: primaryColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class BrowseCategoriesSection extends StatelessWidget {
  const BrowseCategoriesSection({
    super.key,
    required this.allRecords,
    required this.selectedCategory,
    required this.onCategoryTap,
    required this.onViewAllTap,
  });

  final List<MedicalRecord> allRecords;
  final RecordCategory? selectedCategory;
  final ValueChanged<RecordCategory?> onCategoryTap;
  final VoidCallback onViewAllTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final textTheme = Theme.of(context).textTheme;
    final largeScale = MediaQuery.textScalerOf(context).scale(1.0) >= 1.25;
    final columns = largeScale ? 2 : 3;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Browse by Category',
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            TextButton(
              onPressed: onViewAllTap,
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 32),
              ),
              child: const Text('View All'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (int rowStart = 0;
            rowStart < primaryBrowseCategories.length;
            rowStart += columns) ...[
          if (rowStart > 0) const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int c = 0; c < columns; c++) ...[
                  if (c > 0) const SizedBox(width: 10),
                  Expanded(
                    child: rowStart + c < primaryBrowseCategories.length
                        ? _CategoryCardTile(
                            category: primaryBrowseCategories[rowStart + c],
                            count: allRecords
                                .where(
                                  (r) =>
                                      r.category ==
                                      primaryBrowseCategories[rowStart + c],
                                )
                                .length,
                            isSelected: selectedCategory ==
                                primaryBrowseCategories[rowStart + c],
                            onTap: () {
                              final cat = primaryBrowseCategories[rowStart + c];
                              onCategoryTap(
                                selectedCategory == cat ? null : cat,
                              );
                            },
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _CategoryCardTile extends StatelessWidget {
  const _CategoryCardTile({
    required this.category,
    required this.count,
    required this.isSelected,
    required this.onTap,
  });

  final RecordCategory category;
  final int count;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(category, isDark: isDark);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? primaryColor : borderColor,
          width: isSelected ? 1.5 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: visual.tint,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(visual.icon, size: 17, color: visual.accent),
              ),
              const SizedBox(height: 10),
              Text(
                category.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '$count ${count == 1 ? 'record' : 'records'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RecentRecordsSection extends StatelessWidget {
  const RecentRecordsSection({
    super.key,
    required this.records,
    required this.hasDemoData,
    required this.partialError,
    required this.hasActiveFilters,
    required this.onViewAllTap,
    required this.onRetryPartial,
    required this.onRecordTap,
    required this.onRecordMenuTap,
  });

  final List<MedicalRecord> records;
  final bool hasDemoData;
  final String? partialError;
  final bool hasActiveFilters;
  final VoidCallback onViewAllTap;
  final VoidCallback onRetryPartial;
  final ValueChanged<MedicalRecord> onRecordTap;
  final ValueChanged<MedicalRecord> onRecordMenuTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Recent Records',
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (hasDemoData) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF103132)
                      : const Color(0xFFCCFBF1),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Demo Data',
                  style: textTheme.labelSmall?.copyWith(
                    color: primaryColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ],
            const Spacer(),
            TextButton(
              onPressed: onViewAllTap,
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(0, 32),
              ),
              child: Text(hasActiveFilters ? 'Show All' : 'View All'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (partialError != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF2B171A) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.cloud_off_rounded,
                  color: AppColors.error,
                  size: 24,
                ),
                const SizedBox(height: 8),
                Text(
                  'Recent records are unavailable',
                  textAlign: TextAlign.center,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "We couldn't refresh your latest uploads right now.",
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                    minimumSize: const Size(110, 36),
                  ),
                  onPressed: onRetryPartial,
                  child: const Text('Try Again'),
                ),
              ],
            ),
          )
        else if (records.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Icon(LucideIcons.searchX, size: 28, color: subtleText),
                const SizedBox(height: 8),
                Text(
                  'No matching records',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Try adjusting your search keywords or selected category.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
              ],
            ),
          )
        else
          for (int i = 0; i < records.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            _RecordListTileCard(
              record: records[i],
              onTap: () => onRecordTap(records[i]),
              onMenuTap: () => onRecordMenuTap(records[i]),
            ),
          ],
      ],
    );
  }
}

class _RecordListTileCard extends StatelessWidget {
  const _RecordListTileCard({
    required this.record,
    required this.onTap,
    required this.onMenuTap,
  });

  final MedicalRecord record;
  final VoidCallback onTap;
  final VoidCallback onMenuTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final visual = recordCategoryVisual(record.category, isDark: isDark);

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: visual.tint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(visual.icon, color: visual.accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      record.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${record.category.label} • ${DateFormatters.shortDate(record.recordedDate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatRecordFileSummary(record),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: Key('recordMenu_${record.id}'),
                tooltip: 'Record actions',
                onPressed: onMenuTap,
                icon: Icon(Icons.more_vert_rounded, size: 20, color: subtleText),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DocumentStorageCard extends StatelessWidget {
  const DocumentStorageCard({
    super.key,
    required this.storage,
    required this.onManageTap,
  });

  final RecordStorageSummary storage;
  final VoidCallback onManageTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final Color cardBg;
    final Color cardBorder;
    final Color barColor;
    final Color iconBg;
    final Color iconColor;
    final IconData iconData;

    if (storage.isLimitReached) {
      cardBg = isDark ? const Color(0xFF33181A) : const Color(0xFFFEF2F2);
      cardBorder = AppColors.error.withValues(alpha: 0.45);
      barColor = AppColors.error;
      iconBg = isDark ? const Color(0xFF471C20) : const Color(0xFFFEE2E2);
      iconColor = AppColors.error;
      iconData = Icons.warning_amber_rounded;
    } else if (storage.isWarning) {
      cardBg = isDark ? const Color(0xFF32260F) : const Color(0xFFFFFBEB);
      cardBorder = AppColors.warning.withValues(alpha: 0.5);
      barColor = AppColors.warning;
      iconBg = isDark ? const Color(0xFF463413) : const Color(0xFFFEF3C7);
      iconColor = AppColors.warningText;
      iconData = Icons.inventory_2_outlined;
    } else {
      cardBg = isDark ? AppColors.darkSurface : AppColors.surface;
      cardBorder = isDark ? AppColors.darkBorder : AppColors.border;
      barColor = primaryColor;
      iconBg = isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1);
      iconColor = primaryColor;
      iconData = LucideIcons.folder;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(iconData, size: 19, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Your Document Storage',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${storage.usedLabel} of ${storage.limitLabel} used',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: onManageTap,
                style: TextButton.styleFrom(
                  foregroundColor: primaryColor,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 32),
                ),
                child: const Text('Manage Storage'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              value: storage.fraction == 0 && storage.usedMb > 0
                  ? 0.02
                  : storage.fraction,
              minHeight: 6,
              backgroundColor:
                  isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
              color: barColor,
            ),
          ),
          if (storage.isLimitReached) ...[
            const SizedBox(height: 8),
            Text(
              'Storage limit reached. Free up space to upload new records.',
              style: textTheme.bodySmall?.copyWith(
                color: isDark ? const Color(0xFFFCA5A5) : AppColors.errorText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else if (storage.isWarning) ...[
            const SizedBox(height: 8),
            Text(
              'You are approaching your storage limit (${storage.percent}% used).',
              style: textTheme.bodySmall?.copyWith(
                color: isDark ? const Color(0xFFFDE68A) : AppColors.warningText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PrivacySecurityCard extends StatelessWidget {
  const PrivacySecurityCard({
    super.key,
    required this.onPrivacySettingsTap,
  });

  final VoidCallback onPrivacySettingsTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF0FDFA),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: primaryColor.withValues(alpha: isDark ? 0.25 : 0.2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103132) : const Color(0xFFCCFBF1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 19,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your records. Your privacy.',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Manage who can access your documents and control how your health information is stored.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: onPrivacySettingsTap,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Privacy & Data Settings',
                          style: textTheme.labelMedium?.copyWith(
                            color: primaryColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: primaryColor,
                        ),
                      ],
                    ),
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

class OfflinePrivateNoticeCard extends StatelessWidget {
  const OfflinePrivateNoticeCard({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.lock, size: 20, color: subtleText),
          ),
          const SizedBox(height: 10),
          Text(
            'Private records require a connection',
            textAlign: TextAlign.center,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Reconnect to view, upload, or download your medical documents.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
        ],
      ),
    );
  }
}

class RecordsSkeletonView extends StatelessWidget {
  const RecordsSkeletonView({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final shimmerColor =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    final softCard = isDark ? AppColors.darkSurface : const Color(0xFFF1F5F9);

    Widget box({double? width, required double height, double radius = 14}) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: shimmerColor,
          borderRadius: BorderRadius.circular(radius),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
      children: [
        box(height: 46),
        const SizedBox(height: 16),
        Container(
          height: 168,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: softCard,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              box(width: 120, height: 14, radius: 6),
              const SizedBox(height: 12),
              box(width: 210, height: 22, radius: 8),
              const SizedBox(height: 8),
              box(width: 170, height: 14, radius: 6),
              const Spacer(),
              box(height: 40, radius: 10),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(child: box(height: 98, radius: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(height: 98, radius: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(height: 98, radius: 16)),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: box(height: 92, radius: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(height: 92, radius: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(height: 92, radius: 16)),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: box(height: 92, radius: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(height: 92, radius: 16)),
            const SizedBox(width: 10),
            Expanded(child: box(height: 92, radius: 16)),
          ],
        ),
      ],
    );
  }
}

class RecordsFullErrorView extends StatelessWidget {
  const RecordsFullErrorView({
    super.key,
    required this.onRetry,
  });

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF33181A) : AppColors.errorBg,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.cloud_off_rounded,
                color: AppColors.error,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              "Couldn't load your records.",
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Check your connection and try again.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor:
                    isDark ? AppColors.darkBackground : Colors.white,
                minimumSize: const Size(140, 44),
              ),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
