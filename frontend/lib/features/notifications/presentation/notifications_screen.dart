import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/app_notification.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/notifications/controllers/notifications_controller.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool _unreadOnly = false;
  NotificationType? _selectedCategory;

  Future<void> _confirmClearAll() async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Clear all notifications?',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'This will remove all notifications from your inbox.',
                  style: Theme.of(sheetCtx).textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                FilledButton(
                  key: const Key('confirmClearNotificationsButton'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  child: const Text('Clear All Notifications'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (confirmed == true) {
      await ref.read(notificationsControllerProvider.notifier).clearAll();
    }
  }

  String _dateGroupLabel(DateTime dt, DateTime now) {
    final d = DateTime(dt.year, dt.month, dt.day);
    final today = DateTime(now.year, now.month, now.day);
    final diffDays = today.difference(d).inDays;
    if (diffDays <= 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';
    return 'Earlier';
  }

  String _relativeTimeLabel(DateTime dt, DateTime now) {
    final diff = now.difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays == 1) return 'Yesterday';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormatters.shortDate(dt);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final notificationsAsync = ref.watch(notificationsControllerProvider);
    final unreadCount = ref.watch(unreadNotificationsCountProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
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
                      const SizedBox(width: 12),
                      Expanded(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                'Notifications',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (unreadCount > 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: primaryColor,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '$unreadCount',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if ((notificationsAsync.value ?? []).isNotEmpty)
                        IconButton(
                          key: const Key('clearAllNotificationsButton'),
                          tooltip: 'Clear all',
                          onPressed: _confirmClearAll,
                          icon: const Icon(LucideIcons.trash2, size: 18),
                        )
                      else
                        const SizedBox(width: 40),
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
                      "You're offline. Showing cached notifications.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: notificationsAsync.when(
                    loading: () => ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 4,
                      itemBuilder: (_, _) => Container(
                        height: 88,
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
                            const Text('Unable to load notifications.'),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () => ref
                                  .read(
                                    notificationsControllerProvider.notifier,
                                  )
                                  .refresh(),
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (items) {
                      if (items.isEmpty) {
                        return Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                CircleAvatar(
                                  radius: 30,
                                  backgroundColor: isDark
                                      ? const Color(0xFF0E3E3A)
                                      : AppColors.primaryContainer,
                                  child: Icon(
                                    LucideIcons.bellOff,
                                    size: 28,
                                    color: primaryColor,
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  "You're all caught up",
                                  style: textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Appointment, medication, and care updates will appear here.',
                                  textAlign: TextAlign.center,
                                  style: textTheme.bodySmall
                                      ?.copyWith(color: subtleText),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final filtered = items.where((item) {
                        if (_unreadOnly && item.isRead) return false;
                        if (_selectedCategory != null &&
                            item.type != _selectedCategory) {
                          return false;
                        }
                        return true;
                      }).toList();

                      final now = DateTime.now();
                      final groups = <String, List<AppNotification>>{};
                      for (final item in filtered) {
                        final label = _dateGroupLabel(item.createdAt, now);
                        groups.putIfAbsent(label, () => []).add(item);
                      }

                      return RefreshIndicator(
                        onRefresh: () => ref
                            .read(notificationsControllerProvider.notifier)
                            .refresh(),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final isTablet = constraints.maxWidth >= 720;

                            return ListView(
                              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                              children: [
                                if (unreadCount > 0) ...[
                                  Container(
                                    padding: const EdgeInsets.all(14),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF0E3E3A)
                                          : AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          LucideIcons.sparkles,
                                          size: 18,
                                          color: primaryColor,
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            '$unreadCount unread ${unreadCount == 1 ? 'notification' : 'notifications'}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.labelLarge
                                                ?.copyWith(
                                              color: primaryColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        TextButton(
                                          key: const Key('markAllReadButton'),
                                          onPressed: () => ref
                                              .read(
                                                notificationsControllerProvider
                                                    .notifier,
                                              )
                                              .markAllAsRead(),
                                          child: Text(
                                            'Mark all read',
                                            style: TextStyle(
                                              color: primaryColor,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                ],
                                Row(
                                  children: [
                                    ChoiceChip(
                                      key: const Key('filterAllNotifications'),
                                      label: Text('All (${items.length})'),
                                      selected: !_unreadOnly,
                                      onSelected: (_) =>
                                          setState(() => _unreadOnly = false),
                                    ),
                                    const SizedBox(width: 8),
                                    ChoiceChip(
                                      key:
                                          const Key('filterUnreadNotifications'),
                                      label: Text('Unread ($unreadCount)'),
                                      selected: _unreadOnly,
                                      onSelected: (_) =>
                                          setState(() => _unreadOnly = true),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: FilterChip(
                                          label: const Text('All Categories'),
                                          selected: _selectedCategory == null,
                                          onSelected: (_) => setState(
                                            () => _selectedCategory = null,
                                          ),
                                        ),
                                      ),
                                      for (final cat
                                          in NotificationType.values)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(right: 6),
                                          child: FilterChip(
                                            label: Text(cat.label),
                                            selected: _selectedCategory == cat,
                                            onSelected: (_) => setState(
                                              () => _selectedCategory =
                                                  _selectedCategory == cat
                                                      ? null
                                                      : cat,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 14),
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
                                          LucideIcons.filterX,
                                          size: 28,
                                          color: primaryColor,
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          'No notifications in this filter',
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 10),
                                        OutlinedButton(
                                          onPressed: () => setState(() {
                                            _unreadOnly = false;
                                            _selectedCategory = null;
                                          }),
                                          child: const Text('Show All'),
                                        ),
                                      ],
                                    ),
                                  )
                                else
                                  for (final entry in groups.entries) ...[
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 6,
                                        bottom: 8,
                                      ),
                                      child: Text(
                                        entry.key,
                                        style: textTheme.labelLarge?.copyWith(
                                          color: subtleText,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    if (isTablet)
                                      for (var i = 0;
                                          i < entry.value.length;
                                          i += 2) ...[
                                        if (i > 0) const SizedBox(height: 10),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: _buildNotificationTile(
                                                entry.value[i],
                                                now: now,
                                                isDark: isDark,
                                                primaryColor: primaryColor,
                                                borderColor: borderColor,
                                                surfaceColor: surfaceColor,
                                                subtleText: subtleText,
                                              ),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: i + 1 < entry.value.length
                                                  ? _buildNotificationTile(
                                                      entry.value[i + 1],
                                                      now: now,
                                                      isDark: isDark,
                                                      primaryColor:
                                                          primaryColor,
                                                      borderColor: borderColor,
                                                      surfaceColor:
                                                          surfaceColor,
                                                      subtleText: subtleText,
                                                    )
                                                  : const SizedBox.shrink(),
                                            ),
                                          ],
                                        ),
                                      ]
                                    else
                                      for (final item in entry.value) ...[
                                        _buildNotificationTile(
                                          item,
                                          now: now,
                                          isDark: isDark,
                                          primaryColor: primaryColor,
                                          borderColor: borderColor,
                                          surfaceColor: surfaceColor,
                                          subtleText: subtleText,
                                        ),
                                        const SizedBox(height: 10),
                                      ],
                                  ],
                              ],
                            );
                          },
                        ),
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

  Widget _buildNotificationTile(
    AppNotification item, {
    required DateTime now,
    required bool isDark,
    required Color primaryColor,
    required Color borderColor,
    required Color surfaceColor,
    required Color subtleText,
  }) {
    final (icon, tone) = switch (item.type) {
      NotificationType.appointmentReminder => (
          LucideIcons.calendar,
          BadgeTone.info
        ),
      NotificationType.medicationReminder => (
          LucideIcons.pill,
          BadgeTone.warning
        ),
      NotificationType.consultation => (LucideIcons.video, BadgeTone.info),
      NotificationType.medicalRecord => (
          LucideIcons.fileText,
          BadgeTone.success
        ),
      NotificationType.account => (LucideIcons.shieldCheck, BadgeTone.neutral),
      NotificationType.system => (LucideIcons.megaphone, BadgeTone.neutral),
    };

    return Dismissible(
      key: ValueKey('notif_${item.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(18),
        ),
        child: const Icon(LucideIcons.trash2, color: Colors.white),
      ),
      onDismissed: (_) async {
        final notifier = ref.read(notificationsControllerProvider.notifier);
        await notifier.deleteNotification(item.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Notification removed'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => notifier.restoreNotification(item),
            ),
          ),
        );
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () async {
          await ref
              .read(notificationsControllerProvider.notifier)
              .markAsRead(item.id);
          if (!mounted || item.targetRoute == null) return;
          GoRouter.maybeOf(context)?.push(item.targetRoute!);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: item.isRead
                ? surfaceColor
                : (isDark
                    ? const Color(0xFF0E3E3A).withValues(alpha: 0.45)
                    : AppColors.primaryContainer.withValues(alpha: 0.45)),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: item.isRead
                  ? borderColor
                  : primaryColor.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: isDark
                    ? const Color(0xFF0E3E3A)
                    : AppColors.primaryContainer,
                child: Icon(icon, size: 19, color: primaryColor),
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
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: item.isRead
                                  ? FontWeight.w600
                                  : FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        if (!item.isRead) ...[
                          const SizedBox(width: 6),
                          const StatusBadge(label: 'New', tone: BadgeTone.info),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.body,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            height: 1.35,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        StatusBadge(label: item.type.label, tone: tone),
                        const SizedBox(width: 8),
                        Text(
                          _relativeTimeLabel(item.createdAt, now),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: subtleText,
                          ),
                        ),
                      ],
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
}
