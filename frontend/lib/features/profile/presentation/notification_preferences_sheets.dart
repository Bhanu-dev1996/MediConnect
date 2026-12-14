import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_data.dart';

/// Multi-select reminder interval picker sheet for appointments (max 3) and
/// consultations (max 2).
Future<List<String>?> showReminderIntervalsSheet(
  BuildContext context, {
  required String title,
  required String subtitle,
  required List<({String id, String label, bool recommended})> options,
  required List<String> selectedIds,
  required int maxSelections,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final draft = [...selectedIds];

  return showModalBottomSheet<List<String>>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: Theme.of(sheetCtx)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitle,
                            style: Theme.of(sheetCtx)
                                .textTheme
                                .bodySmall
                                ?.copyWith(color: subtleText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFE6F7F4),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${draft.length} of $maxSelections',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final opt in options) ...[
                  Builder(
                    builder: (context) {
                      final selected = draft.contains(opt.id);
                      final atLimit = !selected && draft.length >= maxSelections;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: selected
                              ? (isDark
                                  ? const Color(0xFF0E3330)
                                  : const Color(0xFFE6F7F4))
                              : surfaceColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: selected ? primaryColor : borderColor,
                              width: selected ? 1.4 : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: atLimit
                                ? () {
                                    ScaffoldMessenger.of(sheetCtx)
                                        .showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'You can select up to $maxSelections intervals.',
                                        ),
                                      ),
                                    );
                                  }
                                : () {
                                    setSheetState(() {
                                      if (selected) {
                                        if (draft.length > 1) {
                                          draft.remove(opt.id);
                                        }
                                      } else {
                                        draft.add(opt.id);
                                      }
                                    });
                                  },
                            child: Opacity(
                              opacity: atLimit ? 0.55 : 1,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              opt.label,
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: selected
                                                    ? FontWeight.w600
                                                    : FontWeight.w500,
                                              ),
                                            ),
                                          ),
                                          if (opt.recommended) ...[
                                            const SizedBox(width: 8),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: isDark
                                                    ? const Color(0xFF0E3E3A)
                                                    : const Color(0xFFCCFBF1),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                              ),
                                              child: Text(
                                                'Recommended',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                  color: primaryColor,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    Icon(
                                      selected
                                          ? Icons.check_circle_rounded
                                          : Icons.radio_button_unchecked_rounded,
                                      size: 20,
                                      color: selected
                                          ? primaryColor
                                          : borderColor,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () {
                    final ordered = options
                        .where((o) => draft.contains(o.id))
                        .map((o) => o.id)
                        .toList();
                    Navigator.of(sheetCtx).pop(ordered);
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Apply'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// Quiet Hours Start / End Time selector bottom sheet with Hour, Minute, and
/// AM/PM controls matching the Figma design.
Future<int?> showQuietTimePickerSheet(
  BuildContext context, {
  required String title,
  required int initialMinutes,
  required String scheduleCaption,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final normalized = initialMinutes % (24 * 60);
  var hour24 = normalized ~/ 60;
  var isPm = hour24 >= 12;
  var hour12 = switch (hour24 % 12) {
    0 => 12,
    final h => h,
  };
  var minute = (normalized % 60 ~/ 15) * 15;

  const minuteOptions = [0, 15, 30, 45];

  return showModalBottomSheet<int>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final boxBg =
            isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9);

        void stepHour(int delta) {
          setSheetState(() {
            hour12 = ((hour12 - 1 + delta) % 12) + 1;
          });
        }

        void stepMinute(int delta) {
          setSheetState(() {
            final idx = minuteOptions.indexOf(minute);
            final next = (idx + delta) % minuteOptions.length;
            minute = minuteOptions[next < 0 ? minuteOptions.length - 1 : next];
          });
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  scheduleCaption,
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: boxBg,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _TimeStepColumn(
                        label: 'Hour',
                        value: hour12.toString().padLeft(2, '0'),
                        primaryColor: primaryColor,
                        surfaceColor: surfaceColor,
                        subtleText: subtleText,
                        onDecrement: () => stepHour(-1),
                        onIncrement: () => stepHour(1),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(top: 18),
                        child: Text(
                          ':',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: subtleText,
                          ),
                        ),
                      ),
                      _TimeStepColumn(
                        label: 'Minute',
                        value: minute.toString().padLeft(2, '0'),
                        primaryColor: primaryColor,
                        surfaceColor: surfaceColor,
                        subtleText: subtleText,
                        onDecrement: () => stepMinute(-1),
                        onIncrement: () => stepMinute(1),
                      ),
                      Column(
                        children: [
                          Text(
                            'Period',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: subtleText,
                            ),
                          ),
                          const SizedBox(height: 8),
                          for (final pmChoice in [false, true]) ...[
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => setSheetState(() => isPm = pmChoice),
                              child: Container(
                                width: 58,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: isPm == pmChoice
                                      ? primaryColor
                                      : surfaceColor,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  pmChoice ? 'PM' : 'AM',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: isPm == pmChoice
                                        ? Colors.white
                                        : subtleText,
                                  ),
                                ),
                              ),
                            ),
                            if (!pmChoice) const SizedBox(height: 6),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    final resolvedHour24 = (hour12 % 12) + (isPm ? 12 : 0);
                    Navigator.of(sheetCtx).pop(resolvedHour24 * 60 + minute);
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: const Text('Confirm'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _TimeStepColumn extends StatelessWidget {
  const _TimeStepColumn({
    required this.label,
    required this.value,
    required this.primaryColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onDecrement,
    required this.onIncrement,
  });

  final String label;
  final String value;
  final Color primaryColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: subtleText,
          ),
        ),
        const SizedBox(height: 6),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onIncrement,
          icon: Icon(Icons.keyboard_arrow_up_rounded, color: subtleText),
        ),
        Container(
          width: 60,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: surfaceColor,
            shape: BoxShape.circle,
            border: Border.all(color: primaryColor, width: 1.5),
          ),
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onDecrement,
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: subtleText),
        ),
      ],
    );
  }
}

/// Confirmation sheet to restore recommended notification defaults.
Future<bool> showResetNotificationPreferencesSheet(
  BuildContext context,
) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.rotateCcw,
                  size: 20,
                  color: primaryColor,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Reset notification preferences?',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Restore the recommended notification settings. Optional promotional messages will remain disabled.',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'Updates your local draft only. Tap Save Preferences to apply, and device OS permissions remain unchanged.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Reset Preferences'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Keep Current Preferences'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Discard unsaved notification changes sheet shown on back/cancel when dirty.
Future<bool> showDiscardNotificationChangesSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final discard = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2B2110)
                      : const Color(0xFFFEF3C7),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.circleAlert,
                  size: 22,
                  color: AppColors.warningText,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Discard notification changes?',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your unsaved notification preferences will not be applied.',
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .bodySmall
                  ?.copyWith(color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Keep Editing'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                foregroundColor: AppColors.error,
                backgroundColor:
                    isDark ? const Color(0xFF281518) : const Color(0xFFFFF5F5),
                side: BorderSide(
                  color: AppColors.error.withValues(alpha: 0.35),
                ),
              ),
              child: const Text('Discard Changes'),
            ),
          ],
        ),
      ),
    ),
  );
  return discard ?? false;
}
