import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/doctor.dart';

class BookingStepHeader extends StatelessWidget {
  const BookingStepHeader({
    super.key,
    required this.title,
    required this.onBack,
    this.stepNumber,
    this.totalSteps = 7,
  });

  final String title;
  final VoidCallback onBack;
  final int? stepNumber;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              InkWell(
                key: const Key('bookingBackButton'),
                onTap: onBack,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: const Icon(Icons.arrow_back_rounded, size: 18),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (stepNumber != null)
                      Text(
                        'Step $stepNumber of $totalSteps',
                        style: textTheme.labelSmall?.copyWith(
                          color: subtleText,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 38),
            ],
          ),
        ),
        if (stepNumber != null)
          LinearProgressIndicator(
            value: (stepNumber! / totalSteps).clamp(0.0, 1.0),
            minHeight: 3,
            backgroundColor: borderColor.withValues(alpha: 0.6),
            valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
          ),
      ],
    );
  }
}

class BookingPinnedBottomBar extends StatelessWidget {
  const BookingPinnedBottomBar({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SizedBox(
              width: double.infinity,
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

class BookingInfoBanner extends StatelessWidget {
  const BookingInfoBanner({
    super.key,
    required this.icon,
    required this.text,
    this.title,
    this.tone = BookingBannerTone.mint,
  });

  final IconData icon;
  final String? title;
  final String text;
  final BookingBannerTone tone;

  const BookingInfoBanner.mint({
    super.key,
    required this.icon,
    required this.text,
    this.title,
  }) : tone = BookingBannerTone.mint;

  const BookingInfoBanner.amber({
    super.key,
    required this.icon,
    required this.text,
    this.title,
  }) : tone = BookingBannerTone.amber;

  const BookingInfoBanner.error({
    super.key,
    required this.icon,
    required this.text,
    this.title,
  }) : tone = BookingBannerTone.error;

  const BookingInfoBanner.neutral({
    super.key,
    required this.icon,
    required this.text,
    this.title,
  }) : tone = BookingBannerTone.neutral;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;

    final (bg, border, fg) = switch (tone) {
      BookingBannerTone.mint => (
          isDark ? const Color(0xFF0E3B37) : AppColors.primaryContainer,
          isDark ? const Color(0xFF1D625B) : const Color(0xFFB7E8E5),
          isDark ? AppColors.secondary : AppColors.primary,
        ),
      BookingBannerTone.amber => (
          isDark ? const Color(0xFF3A2D12) : const Color(0xFFFFFBEB),
          isDark ? const Color(0xFF6B4F1D) : const Color(0xFFFDE68A),
          isDark ? const Color(0xFFFBBF24) : const Color(0xFF92400E),
        ),
      BookingBannerTone.error => (
          isDark ? const Color(0xFF3E181B) : const Color(0xFFFEF2F2),
          isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA),
          isDark ? const Color(0xFFFCA5A5) : AppColors.error,
        ),
      BookingBannerTone.neutral => (
          isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
          borderColor,
          Theme.of(context).colorScheme.onSurfaceVariant,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: fg),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (title != null) ...[
                  Text(
                    title!,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: fg,
                    ),
                  ),
                  const SizedBox(height: 2),
                ],
                Text(
                  text,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.4,
                    color: fg,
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

enum BookingBannerTone { mint, amber, error, neutral }

class DoctorMiniSummaryCard extends StatelessWidget {
  const DoctorMiniSummaryCard({
    super.key,
    required this.doctor,
    this.caption = 'Selected Doctor',
    this.trailing,
  });

  final Doctor doctor;
  final String caption;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: Color(doctor.accentHex).withValues(alpha: 0.14),
            child: Text(
              doctor.initials,
              style: TextStyle(
                color: Color(doctor.accentHex),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (caption.isNotEmpty)
                  Text(
                    caption,
                    style: textTheme.labelSmall?.copyWith(
                      color: subtleText,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                Text(
                  doctor.fullName,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${doctor.specialty} • ${doctor.clinicName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

class SelectableDoctorBookingCard extends StatelessWidget {
  const SelectableDoctorBookingCard({
    super.key,
    required this.doctor,
    required this.isSelected,
    required this.onViewProfile,
    required this.onSelect,
  });

  final Doctor doctor;
  final bool isSelected;
  final VoidCallback onViewProfile;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSelected ? primaryColor : borderColor,
          width: isSelected ? 1.8 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 23,
                backgroundColor: Color(doctor.accentHex).withValues(alpha: 0.14),
                child: Text(
                  doctor.initials,
                  style: TextStyle(
                    color: Color(doctor.accentHex),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doctor.fullName,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      doctor.specialty,
                      style: textTheme.bodySmall?.copyWith(
                        color: primaryColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${doctor.experienceYears} yrs exp • ${doctor.supportsTelehealth ? "In-person & Video" : "In-person Only"}',
                      style: textTheme.labelSmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  DateFormatters.currency(doctor.consultationFee),
                  style: textTheme.labelMedium?.copyWith(
                    color: primaryColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onViewProfile,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text('View Profile'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: isSelected
                    ? FilledButton.icon(
                        onPressed: onSelect,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                        ),
                        icon: const Icon(Icons.check_rounded, size: 16),
                        label: const Text('Selected'),
                      )
                    : OutlinedButton(
                        onPressed: onSelect,
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          side: BorderSide(color: primaryColor),
                          foregroundColor: primaryColor,
                        ),
                        child: const Text('Select Doctor'),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BookingDoctorsLoadingSkeleton extends StatelessWidget {
  const BookingDoctorsLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;

    return Column(
      children: List.generate(3, (index) {
        return Padding(
          padding: EdgeInsets.only(bottom: index == 2 ? 0 : 12),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: boxColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        height: 14,
                        width: 150,
                        decoration: BoxDecoration(
                          color: boxColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        height: 11,
                        width: 105,
                        decoration: BoxDecoration(
                          color: boxColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}

class BookingDoctorsEmptyState extends StatelessWidget {
  const BookingDoctorsEmptyState({
    super.key,
    required this.onReset,
  });

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
      child: Column(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: isDark
                ? const Color(0xFF0E3E3A)
                : AppColors.primaryContainer,
            child: Icon(LucideIcons.searchX, size: 28, color: primaryColor),
          ),
          const SizedBox(height: 14),
          Text(
            'No matching doctors',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'No doctors match your active filters. Try resetting filters or searching another specialty.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: onReset,
            style: FilledButton.styleFrom(
              minimumSize: const Size(140, 42),
              backgroundColor: primaryColor,
              foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
            ),
            child: const Text('Reset Filters'),
          ),
        ],
      ),
    );
  }
}

Future<bool> showCancelAppointmentSheet(
  BuildContext context,
  Appointment appointment,
) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
      final textTheme = Theme.of(sheetCtx).textTheme;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: CircleAvatar(
                  radius: 26,
                  backgroundColor: isDark
                      ? const Color(0xFF3E181B)
                      : AppColors.errorBg,
                  child: const Icon(
                    Icons.event_busy_rounded,
                    color: AppColors.error,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Cancel appointment?',
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'This will release your ${DateFormatters.dateTime(appointment.scheduledAt)} slot with ${appointment.doctorName}. You can always rebook later.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('confirmCancelAppointmentButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  foregroundColor: Colors.white,
                ),
                onPressed: () => Navigator.of(sheetCtx).pop(true),
                child: const Text('Yes, Cancel Appointment'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(sheetCtx).pop(false),
                child: const Text('Keep Appointment'),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result == true;
}
