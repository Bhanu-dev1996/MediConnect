import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_data.dart';
import 'package:mediconnect/features/profile/presentation/notification_preferences_sheets.dart';

/// Full Notification Preferences screen allowing patients to configure
/// reminders, timing intervals, delivery channels, quiet hours, and privacy.
class NotificationPreferencesScreen extends ConsumerStatefulWidget {
  const NotificationPreferencesScreen({super.key});

  @override
  ConsumerState<NotificationPreferencesScreen> createState() =>
      _NotificationPreferencesScreenState();
}

class _NotificationPreferencesScreenState
    extends ConsumerState<NotificationPreferencesScreen> {
  NotificationPreferencesData _initial = const NotificationPreferencesData();
  NotificationPreferencesData _draft = const NotificationPreferencesData();
  DeviceNotificationPermission _devicePermission = kIsWeb
      ? DeviceNotificationPermission.unsupported
      : DeviceNotificationPermission.allowed;

  bool _isLoading = true;
  bool _loadError = false;
  bool _isOffline = false;
  bool _isSaving = false;
  String? _saveErrorMessage;
  bool _allowPopOnce = false;

  bool get _isDirty => _draft != _initial;

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() {
      _isLoading = true;
      _loadError = false;
      _saveErrorMessage = null;
    });
    try {
      var loaded = await loadLocalNotificationPreferences();
      var offline = false;

      if (!const bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false)) {
        try {
          final res = await ref
              .read(apiClientProvider)
              .dio
              .get<Map<String, dynamic>>('/preferences');
          final data = res.data;
          if (data != null) {
            final nested = data['notification_preferences'];
            if (nested is Map<String, dynamic> && nested.isNotEmpty) {
              loaded = NotificationPreferencesData.fromJson(nested);
            }
            loaded = loaded.copyWith(
              appointmentReminders: (data['appointment_reminders'] as bool?) ??
                  loaded.appointmentReminders,
              medicationReminders: (data['medication_reminders'] as bool?) ??
                  loaded.medicationReminders,
            );
            await saveLocalNotificationPreferences(loaded);
          }
        } on DioException catch (e) {
          offline = e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout;
        } catch (_) {
          // Keep local draft seamlessly if remote sync is unavailable.
        }
      }

      if (!mounted) return;
      setState(() {
        _initial = loaded;
        _draft = loaded;
        _isOffline = offline;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = true;
        _isLoading = false;
      });
    }
  }

  Future<void> _handleReset() async {
    final confirmed = await showResetNotificationPreferencesSheet(context);
    if (!confirmed || !mounted) return;
    setState(() {
      _draft = NotificationPreferencesData.recommendedDefaults();
      _saveErrorMessage = null;
    });
  }

  Future<void> _handleCancelOrBack() async {
    if (_isSaving) return;
    if (_isDirty) {
      final discard = await showDiscardNotificationChangesSheet(context);
      if (!discard || !mounted) return;
    }
    _allowPopOnce = true;
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _savePreferences() async {
    if (_isSaving || !_isDirty || _isOffline) return;
    setState(() {
      _isSaving = true;
      _saveErrorMessage = null;
    });

    try {
      await saveLocalNotificationPreferences(_draft);

      if (!const bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false)) {
        try {
          await ref.read(apiClientProvider).dio.patch<Map<String, dynamic>>(
            '/preferences',
            data: {
              'appointment_reminders': _draft.appointmentReminders,
              'medication_reminders': _draft.medicationReminders,
              'notification_preferences': _draft.toJson(),
            },
          );
        } on DioException catch (e) {
          final noNetwork = e.type == DioExceptionType.connectionError ||
              e.type == DioExceptionType.connectionTimeout;
          if (noNetwork) {
            if (!mounted) return;
            setState(() {
              _isSaving = false;
              _isOffline = true;
              _saveErrorMessage =
                  "We couldn't save your preferences. Please check your connection and try again.";
            });
            return;
          }
          // Non-connection server errors on optional sync are surfaced cleanly.
          if (!mounted) return;
          setState(() {
            _isSaving = false;
            _saveErrorMessage =
                "We couldn't save your preferences. Please try again.";
          });
          return;
        }
      }

      if (!mounted) return;
      setState(() {
        _initial = _draft;
        _isSaving = false;
        _isOffline = false;
      });
      _allowPopOnce = true;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveErrorMessage =
            "We couldn't save your preferences. Please try again.";
      });
    }
  }

  Future<void> _editAppointmentIntervals() async {
    final chosen = await showReminderIntervalsSheet(
      context,
      title: 'Remind me before appointments',
      subtitle: 'Select up to 3 intervals (at least 1 required).',
      options: NotificationPreferencesData.appointmentIntervalOptions,
      selectedIds: _draft.appointmentIntervals,
      maxSelections: 3,
    );
    if (chosen != null && mounted) {
      setState(() {
        _draft = _draft.copyWith(appointmentIntervals: chosen);
      });
    }
  }

  Future<void> _editConsultationIntervals() async {
    final chosen = await showReminderIntervalsSheet(
      context,
      title: 'Remind me before consultations',
      subtitle: 'Select up to 2 intervals. Duplicate alerts for the same event are avoided.',
      options: NotificationPreferencesData.consultationIntervalOptions,
      selectedIds: _draft.consultationIntervals,
      maxSelections: 2,
    );
    if (chosen != null && mounted) {
      setState(() {
        _draft = _draft.copyWith(consultationIntervals: chosen);
      });
    }
  }

  Future<void> _pickQuietStartTime() async {
    final picked = await showQuietTimePickerSheet(
      context,
      title: 'Select Start Time',
      initialMinutes: _draft.quietStartMinutes,
      scheduleCaption:
          'Quiet hours: ${NotificationPreferencesData.formatMinutes(_draft.quietStartMinutes)} - ${NotificationPreferencesData.formatMinutes(_draft.quietEndMinutes)}',
    );
    if (picked != null && mounted) {
      setState(() {
        _draft = _draft.copyWith(quietStartMinutes: picked);
      });
    }
  }

  Future<void> _pickQuietEndTime() async {
    final picked = await showQuietTimePickerSheet(
      context,
      title: 'Select End Time',
      initialMinutes: _draft.quietEndMinutes,
      scheduleCaption:
          'Quiet hours: ${NotificationPreferencesData.formatMinutes(_draft.quietStartMinutes)} - ${NotificationPreferencesData.formatMinutes(_draft.quietEndMinutes)} (overnight)',
    );
    if (picked != null && mounted) {
      setState(() {
        _draft = _draft.copyWith(quietEndMinutes: picked);
      });
    }
  }

  void _toggleQuietDay(int day) {
    final next = [..._draft.quietDays];
    if (next.contains(day)) {
      if (next.length == 1) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Select at least one day for quiet hours.'),
          ),
        );
        return;
      }
      next.remove(day);
    } else {
      next.add(day);
    }
    next.sort();
    setState(() {
      _draft = _draft.copyWith(quietDays: next);
    });
  }

  void _toggleEveryDay() {
    setState(() {
      _draft = _draft.copyWith(
        quietDays: _draft.quietDays.length == 7
            ? const [1, 2, 3, 4, 5]
            : const [1, 2, 3, 4, 5, 6, 7],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;

    return PopScope(
      canPop: _allowPopOnce || !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleCancelOrBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: _isLoading
              ? _NotificationLoadingSkeleton(
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  onBack: _handleCancelOrBack,
                )
              : _loadError
                  ? _LoadPreferencesErrorView(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                      onRetry: _loadAll,
                      onBack: _handleCancelOrBack,
                    )
                  : isTablet
                      ? _buildTabletLayout(
                          context: context,
                          patient: patient,
                          isDark: isDark,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                        )
                      : _buildMobileLayout(
                          context: context,
                          patient: patient,
                          isDark: isDark,
                          borderColor: borderColor,
                          surfaceColor: surfaceColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          textTheme: textTheme,
                        ),
        ),
      ),
    );
  }

  Widget _buildMobileLayout({
    required BuildContext context,
    required Patient? patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      children: [
        _NotificationTopBar(
          isDirty: _isDirty,
          primaryColor: primaryColor,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          textTheme: textTheme,
          onBack: _handleCancelOrBack,
          onReset: _handleReset,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
            children: [
              Text(
                'Stay informed, your way.',
                style: textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose the reminders and updates that matter most to you.',
                style: textTheme.bodyMedium?.copyWith(
                  color: subtleText,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              if (_isOffline) ...[
                _OfflineWarningBanner(isDark: isDark, subtleText: subtleText),
                const SizedBox(height: 12),
              ],
              if (_saveErrorMessage != null) ...[
                _SaveErrorBanner(
                  message: _saveErrorMessage!,
                  isDark: isDark,
                  onRetry: _savePreferences,
                ),
                const SizedBox(height: 12),
              ],
              _ControlHeroCard(
                draft: _draft,
                isDark: isDark,
              ),
              const SizedBox(height: 14),
              _DevicePermissionCard(
                permission: _devicePermission,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onEnable: () => setState(
                  () => _devicePermission = DeviceNotificationPermission.allowed,
                ),
                onOpenSettings: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Open your device Settings app > Apps > Healora > Notifications.',
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 20),
              ..._buildAllPreferenceSections(
                patient: patient,
                isDark: isDark,
                borderColor: borderColor,
                surfaceColor: surfaceColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
              ),
              const SizedBox(height: 18),
              _EssentialMessagesCard(
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
            ],
          ),
        ),
        _BottomActionBar(
          isDirty: _isDirty,
          isOffline: _isOffline,
          isSaving: _isSaving,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onSave: _savePreferences,
          onCancel: _handleCancelOrBack,
        ),
      ],
    );
  }

  Widget _buildTabletLayout({
    required BuildContext context,
    required Patient? patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final canSave = _isDirty && !_isOffline && !_isSaving;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
          child: Row(
            children: [
              _SquareIconButton(
                key: const Key('notifBackButton'),
                icon: Icons.arrow_back_rounded,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onTap: _handleCancelOrBack,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Notifications',
                          style: textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (_isDirty) ...[
                          const SizedBox(width: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFE6F7F4),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              'Unsaved Changes',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: primaryColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Choose the reminders and updates that matter most to you.',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _handleReset,
                child: const Text('Reset'),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: canSave ? _savePreferences : null,
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(LucideIcons.check, size: 16),
                label: Text(
                  _isSaving ? 'Saving...' : 'Save Preferences',
                ),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: borderColor),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 320,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_isOffline) ...[
                        _OfflineWarningBanner(
                          isDark: isDark,
                          subtleText: subtleText,
                        ),
                        const SizedBox(height: 14),
                      ],
                      if (_saveErrorMessage != null) ...[
                        _SaveErrorBanner(
                          message: _saveErrorMessage!,
                          isDark: isDark,
                          onRetry: _savePreferences,
                        ),
                        const SizedBox(height: 14),
                      ],
                      _ControlHeroCard(draft: _draft, isDark: isDark),
                      const SizedBox(height: 14),
                      _DevicePermissionCard(
                        permission: _devicePermission,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onEnable: () => setState(
                          () => _devicePermission =
                              DeviceNotificationPermission.allowed,
                        ),
                        onOpenSettings: () {},
                      ),
                      const SizedBox(height: 14),
                      _EssentialMessagesCard(
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: _buildAllPreferenceSections(
                      patient: patient,
                      isDark: isDark,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      textTheme: textTheme,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildAllPreferenceSections({
    required Patient? patient,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final emailText = patient?.email ?? 'your registered email';
    final emailVerified = patient?.isEmailVerified ?? true;
    final previewText = _draft.showNotificationPreviews
        ? 'Appointment reminder: Tomorrow at 10:30 AM.'
        : 'You have a new update in Healora.';

    return [
      _SectionHeader(
        title: 'Healthcare Reminders',
        subtitle: 'Stay organized with your healthcare activities.',
        textTheme: textTheme,
        subtleText: subtleText,
      ),
      const SizedBox(height: 10),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SwitchPreferenceRow(
            icon: LucideIcons.calendarClock,
            title: 'Appointment Reminders',
            subtitle: 'Reminders before scheduled appointments.',
            value: _draft.appointmentReminders,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(appointmentReminders: v),
            ),
            subAction: _draft.appointmentReminders
                ? _IntervalSubRow(
                    label: 'Remind me before appointments',
                    value: _draft.formattedAppointmentIntervals,
                    isDark: isDark,
                    subtleText: subtleText,
                    onTap: _editAppointmentIntervals,
                  )
                : null,
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.pill,
            title: 'Medication Reminders',
            badge: 'Preview',
            subtitle:
                'Reminders based on your medication schedule. Timing & dosage stay in Medications.',
            value: _draft.medicationReminders,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(medicationReminders: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.video,
            title: 'Consultation Reminders',
            subtitle: 'Reminders before online consultations.',
            value: _draft.consultationReminders,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(consultationReminders: v),
            ),
            subAction: _draft.consultationReminders
                ? _IntervalSubRow(
                    label: 'Remind me before consultations',
                    value: _draft.formattedConsultationIntervals,
                    isDark: isDark,
                    subtleText: subtleText,
                    onTap: _editConsultationIntervals,
                  )
                : null,
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.heartPulse,
            title: 'Health Check-in Reminders',
            subtitle: 'Optional reminders to record your health readings.',
            value: _draft.healthCheckInReminders,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(healthCheckInReminders: v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      _SectionHeader(
        title: 'Healthcare Updates',
        subtitle: 'Keep track of changes to your healthcare activities.',
        textTheme: textTheme,
        subtleText: subtleText,
      ),
      const SizedBox(height: 10),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SwitchPreferenceRow(
            icon: LucideIcons.calendarCheck,
            title: 'Booking Updates',
            subtitle:
                'Optional alerts about confirmations, cancellations, and rescheduling.',
            value: _draft.bookingUpdates,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(bookingUpdates: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.fileText,
            title: 'Medical Record Updates',
            subtitle: 'Alerts when reports and medical records are ready.',
            value: _draft.medicalRecordUpdates,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(medicalRecordUpdates: v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _MutedInfoNote(
        isDark: isDark,
        subtleText: subtleText,
        text:
            'Turning off optional alerts does not delete your bookings or medical records. All status details remain in their modules, and lock-screen alerts hide clinical details by default.',
      ),
      const SizedBox(height: 20),
      _SectionHeader(
        title: 'News & Updates',
        subtitle: 'Choose whether to receive additional content from Healora.',
        textTheme: textTheme,
        subtleText: subtleText,
      ),
      const SizedBox(height: 10),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SwitchPreferenceRow(
            icon: LucideIcons.newspaper,
            title: 'Health Articles & Tips',
            subtitle: 'Educational articles and general wellness content.',
            value: _draft.healthArticlesTips,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(healthArticlesTips: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.megaphone,
            title: 'Offers & Announcements',
            subtitle: 'Optional promotions and application announcements.',
            value: _draft.offersAnnouncements,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(offersAnnouncements: v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _MutedInfoNote(
        isDark: isDark,
        subtleText: subtleText,
        text:
            'Optional communications are opt-in and stay off by default, even if you reset your notification preferences.',
      ),
      const SizedBox(height: 20),
      _SectionHeader(
        title: 'Delivery Channels',
        subtitle: 'Choose how you receive optional updates.',
        textTheme: textTheme,
        subtleText: subtleText,
      ),
      const SizedBox(height: 10),
      if (_draft.allDeliveryChannelsOff) ...[
        _OptionalPausedCard(
          isDark: isDark,
          subtleText: subtleText,
          onEnableInApp: () => setState(
            () => _draft = _draft.copyWith(inAppNotifications: true),
          ),
        ),
        const SizedBox(height: 12),
      ],
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SwitchPreferenceRow(
            icon: LucideIcons.smartphone,
            title: 'In-App Notifications',
            subtitle:
                'Receive optional updates in your Healora notification centre.',
            value: _draft.inAppNotifications,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(inAppNotifications: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.bellRing,
            title: 'Push Notifications',
            subtitle:
                'Receive supported alerts on your device. Device permission is managed separately.',
            value: _draft.pushNotifications,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(pushNotifications: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          _SwitchPreferenceRow(
            icon: LucideIcons.mail,
            title: 'Email Notifications',
            badge: emailVerified ? 'Verified' : null,
            badgeIsPositive: emailVerified,
            subtitle: 'Receive supported optional updates at $emailText.',
            value: _draft.emailNotifications,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(emailNotifications: v),
            ),
          ),
        ],
      ),
      const SizedBox(height: 20),
      _SectionHeader(
        title: 'Quiet Hours',
        subtitle:
            'Pause supported non-essential notifications during selected hours.',
        textTheme: textTheme,
        subtleText: subtleText,
      ),
      const SizedBox(height: 10),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SwitchPreferenceRow(
            icon: LucideIcons.moon,
            title: 'Do Not Disturb',
            subtitle: _draft.doNotDisturb
                ? 'Quiet hours: ${NotificationPreferencesData.formatMinutes(_draft.quietStartMinutes)} - ${NotificationPreferencesData.formatMinutes(_draft.quietEndMinutes)}'
                : 'Pause supported non-essential notifications during selected hours.',
            value: _draft.doNotDisturb,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(doNotDisturb: v),
            ),
          ),
          if (_draft.doNotDisturb) ...[
            Divider(height: 1, color: borderColor),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _QuietTimeTile(
                          label: 'Start Time',
                          value: NotificationPreferencesData.formatMinutes(
                            _draft.quietStartMinutes,
                          ),
                          isDark: isDark,
                          borderColor: borderColor,
                          onTap: _pickQuietStartTime,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _QuietTimeTile(
                          label: 'End Time',
                          value: NotificationPreferencesData.formatMinutes(
                            _draft.quietEndMinutes,
                          ),
                          isDark: isDark,
                          borderColor: borderColor,
                          onTap: _pickQuietEndTime,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Time Zone',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: subtleText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'Asia/Kolkata',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          'Device suggestion',
                          style: TextStyle(fontSize: 11.5, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Active Days',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _toggleEveryDay,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _draft.quietDays.length == 7
                                ? (isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFCCFBF1))
                                : (isDark
                                    ? AppColors.darkSurfaceAlt
                                    : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            'Every Day',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: _draft.quietDays.length == 7
                                  ? primaryColor
                                  : subtleText,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final day in NotificationPreferencesData.weekDays)
                        Builder(
                          builder: (context) {
                            final active = _draft.quietDays.contains(day.day);
                            return InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () => _toggleQuietDay(day.day),
                              child: Container(
                                width: 42,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: active
                                      ? (isDark
                                          ? const Color(0xFF0E3330)
                                          : const Color(0xFFCCFBF1))
                                      : (isDark
                                          ? AppColors.darkSurfaceAlt
                                          : const Color(0xFFF1F5F9)),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: active ? primaryColor : borderColor,
                                  ),
                                ),
                                child: Text(
                                  day.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: active ? primaryColor : subtleText,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Text(
                          'Selected schedule',
                          style: TextStyle(fontSize: 11.5, color: subtleText),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${_draft.formattedQuietDays} · ${NotificationPreferencesData.formatMinutes(_draft.quietStartMinutes)} - ${NotificationPreferencesData.formatMinutes(_draft.quietEndMinutes)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  _MutedInfoNote(
                    isDark: isDark,
                    subtleText: subtleText,
                    text:
                        'Scheduled healthcare reminders may still appear during quiet hours. Quiet hours apply only to supported non-essential delivery channels.',
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      const SizedBox(height: 20),
      _SectionHeader(
        title: 'Notification Privacy',
        subtitle: null,
        textTheme: textTheme,
        subtleText: subtleText,
      ),
      const SizedBox(height: 10),
      _GroupedCard(
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        children: [
          _SwitchPreferenceRow(
            icon: _draft.showNotificationPreviews
                ? LucideIcons.eye
                : LucideIcons.eyeOff,
            title: 'Show Notification Previews',
            subtitle:
                'Allow notification content to appear in supported device notifications.',
            value: _draft.showNotificationPreviews,
            isDark: isDark,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (v) => setState(
              () => _draft = _draft.copyWith(showNotificationPreviews: v),
            ),
          ),
          Divider(height: 1, color: borderColor),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Example lock-screen preview (Previews ${_draft.showNotificationPreviews ? 'On' : 'Off'})',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: subtleText,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.bell, size: 15, color: primaryColor),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          previewText,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Sensitive details such as diagnoses, test results, or prescriptions are never shown in device previews. OS lock-screen settings take precedence.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ];
  }
}

class _NotificationTopBar extends StatelessWidget {
  const _NotificationTopBar({
    required this.isDirty,
    required this.primaryColor,
    required this.surfaceColor,
    required this.borderColor,
    required this.textTheme,
    required this.onBack,
    required this.onReset,
  });

  final bool isDirty;
  final Color primaryColor;
  final Color surfaceColor;
  final Color borderColor;
  final TextTheme textTheme;
  final VoidCallback onBack;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _SquareIconButton(
              key: const Key('notifBackButton'),
              icon: Icons.arrow_back_rounded,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Notifications',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (isDirty)
                    Text(
                      'Unsaved Changes',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: primaryColor,
                      ),
                    ),
                ],
              ),
            ),
            TextButton(
              key: const Key('notifResetButton'),
              onPressed: onReset,
              style: TextButton.styleFrom(
                foregroundColor: primaryColor,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                minimumSize: const Size(48, 36),
              ),
              child: const Text(
                'Reset',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SquareIconButton extends StatelessWidget {
  const _SquareIconButton({
    super.key,
    required this.icon,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

  final IconData icon;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: 20),
        ),
      ),
    );
  }
}

class _ControlHeroCard extends StatelessWidget {
  const _ControlHeroCard({
    required this.draft,
    required this.isDark,
  });

  final NotificationPreferencesData draft;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final enabled = draft.enabledCategoryCount;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0A6B60), Color(0xFF064841)]
              : const [Color(0xFF087F72), Color(0xFF066359)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  LucideIcons.bell,
                  size: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "You're in control.",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Personalize how Healora keeps you informed.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$enabled of 8 notification categories enabled.',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (draft.inAppNotifications)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'In-App',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: enabled / 8,
                    minHeight: 5,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Color(0xFF5EEAD4),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Essential security messages are managed separately.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _DevicePermissionCard extends StatelessWidget {
  const _DevicePermissionCard({
    required this.permission,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onEnable,
    required this.onOpenSettings,
  });

  final DeviceNotificationPermission permission;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onEnable;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final isDisabled = permission == DeviceNotificationPermission.disabled;
    final cardBg = isDisabled
        ? (isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF7E6))
        : surfaceColor;
    final cardBorder = isDisabled
        ? (isDark ? const Color(0xFF5A4319) : const Color(0xFFF5D89A))
        : borderColor;

    final (title, subtitle, badge, badgeBg, badgeFg, icon) =
        switch (permission) {
      DeviceNotificationPermission.allowed => (
          'Device notifications allowed.',
          'Your device allows Healora to display notifications.',
          'Allowed',
          isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
          primaryColor,
          LucideIcons.bellRing,
        ),
      DeviceNotificationPermission.prompt => (
          'Enable device notifications.',
          'Allow notifications to receive supported reminders on this device.',
          null,
          Colors.transparent,
          primaryColor,
          LucideIcons.bell,
        ),
      DeviceNotificationPermission.disabled => (
          'Device notifications are disabled.',
          'You can enable notifications from your device settings.',
          'Off',
          isDark ? const Color(0xFF473312) : const Color(0xFFFEF3C7),
          isDark ? const Color(0xFFFBBF24) : AppColors.warningText,
          LucideIcons.bellOff,
        ),
      DeviceNotificationPermission.unsupported => (
          'Device notifications unavailable.',
          'This notification capability is not available in the current environment.',
          'Unsupported',
          isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
          subtleText,
          LucideIcons.info,
        ),
    };

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: badgeFg.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: badgeFg),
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
                            title,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: badgeBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              badge,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: badgeFg,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (permission == DeviceNotificationPermission.prompt) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onEnable,
              icon: const Icon(LucideIcons.bell, size: 16),
              label: const Text('Enable Notifications'),
            ),
          ] else if (permission == DeviceNotificationPermission.disabled) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: onOpenSettings,
              icon: const Icon(LucideIcons.settings, size: 15),
              label: const Text('Open Device Settings'),
            ),
          ] else ...[
            const SizedBox(height: 10),
            _MutedInfoNote(
              isDark: isDark,
              subtleText: subtleText,
              text: permission == DeviceNotificationPermission.unsupported
                  ? 'In-app notifications remain available in your Healora notification centre.'
                  : 'Operating system permissions are device-specific and separate from your account preferences.',
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.textTheme,
    required this.subtleText,
  });

  final String title;
  final String? subtitle;
  final TextTheme textTheme;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle!,
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
        ],
      ],
    );
  }
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.children,
  });

  final Color surfaceColor;
  final Color borderColor;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

class _SwitchPreferenceRow extends StatelessWidget {
  const _SwitchPreferenceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
    required this.onChanged,
    this.badge,
    this.badgeIsPositive = false,
    this.subAction,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<bool> onChanged;
  final String? badge;
  final bool badgeIsPositive;
  final Widget? subAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: value
                      ? (isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4))
                      : (isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF1F5F9)),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: value ? primaryColor : subtleText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeIsPositive
                                  ? (isDark
                                      ? const Color(0xFF0E3E3A)
                                      : const Color(0xFFE6F7F4))
                                  : (isDark
                                      ? AppColors.darkSurfaceAlt
                                      : const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              badge!,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: badgeIsPositive
                                    ? primaryColor
                                    : subtleText,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              AppSwitch(
                value: value,
                onChanged: onChanged,
              ),
            ],
          ),
          if (subAction != null) ...[
            const SizedBox(height: 10),
            subAction!,
          ],
        ],
      ),
    );
  }
}

class _IntervalSubRow extends StatelessWidget {
  const _IntervalSubRow({
    required this.label,
    required this.value,
    required this.isDark,
    required this.subtleText,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isDark;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(fontSize: 11, color: subtleText),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: const TextStyle(
                        fontSize: 12.5,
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
      ),
    );
  }
}

class _QuietTimeTile extends StatelessWidget {
  const _QuietTimeTile({
    required this.label,
    required this.value,
    required this.isDark,
    required this.borderColor,
    required this.onTap,
  });

  final String label;
  final String value;
  final bool isDark;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionalPausedCard extends StatelessWidget {
  const _OptionalPausedCard({
    required this.isDark,
    required this.subtleText,
    required this.onEnableInApp,
  });

  final bool isDark;
  final Color subtleText;
  final VoidCallback onEnableInApp;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF7E6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF5A4319) : const Color(0xFFF5D89A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.bellOff,
                size: 18,
                color: AppColors.warningText,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Optional notifications are paused.',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Your healthcare information remains available in Healora. Essential account and security messages may still be delivered.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onEnableInApp,
            icon: const Icon(LucideIcons.smartphone, size: 16),
            label: const Text('Enable In-App Notifications'),
          ),
        ],
      ),
    );
  }
}

class _EssentialMessagesCard extends StatelessWidget {
  const _EssentialMessagesCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  LucideIcons.shieldCheck,
                  size: 18,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Essential Account Messages',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Security alerts, verification messages and important account-related communications are managed separately from optional notification preferences.',
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.lock, size: 13, color: subtleText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Always managed for your account protection and cannot be turned off here.',
                    style: TextStyle(fontSize: 11.5, color: subtleText),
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

class _MutedInfoNote extends StatelessWidget {
  const _MutedInfoNote({
    required this.isDark,
    required this.subtleText,
    required this.text,
  });

  final bool isDark;
  final Color subtleText;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(LucideIcons.info, size: 14, color: subtleText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomActionBar extends StatelessWidget {
  const _BottomActionBar({
    required this.isDirty,
    required this.isOffline,
    required this.isSaving,
    required this.surfaceColor,
    required this.borderColor,
    required this.onSave,
    required this.onCancel,
  });

  final bool isDirty;
  final bool isOffline;
  final bool isSaving;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final canSave = isDirty && !isOffline && !isSaving;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: surfaceColor,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton.icon(
            key: const Key('notifSavePreferencesButton'),
            onPressed: canSave ? onSave : null,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            icon: isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(LucideIcons.check, size: 18),
            label: Text(
              isSaving ? 'Saving Preferences...' : 'Save Preferences',
            ),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: isSaving ? null : onCancel,
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
  }
}

class _OfflineWarningBanner extends StatelessWidget {
  const _OfflineWarningBanner({
    required this.isDark,
    required this.subtleText,
  });

  final bool isDark;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF7E6),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark ? const Color(0xFF5A4319) : const Color(0xFFF5D89A),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                LucideIcons.wifiOff,
                size: 17,
                color: AppColors.warningText,
              ),
              SizedBox(width: 8),
              Text(
                "You're offline.",
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.warningText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Connect to the internet to save your notification preferences. You can still review or edit your draft locally.',
            style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
          ),
        ],
      ),
    );
  }
}

class _SaveErrorBanner extends StatelessWidget {
  const _SaveErrorBanner({
    required this.message,
    required this.isDark,
    required this.onRetry,
  });

  final String message;
  final bool isDark;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2B1518) : const Color(0xFFFFF5F5),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.4),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.circleAlert,
                size: 17,
                color: AppColors.error,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.error,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: onRetry,
            icon: const Icon(LucideIcons.rotateCcw, size: 14),
            label: const Text('Retry'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
              minimumSize: const Size(0, 34),
            ),
          ),
        ],
      ),
    );
  }
}

class _LoadPreferencesErrorView extends StatelessWidget {
  const _LoadPreferencesErrorView({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onRetry,
    required this.onBack,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onRetry;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _SquareIconButton(
                    icon: Icons.arrow_back_rounded,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    onTap: onBack,
                  ),
                ),
                Text(
                  'Notifications',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    LucideIcons.bellOff,
                    size: 36,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Unable to load preferences.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Please try again to view your notification settings.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: subtleText),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(LucideIcons.rotateCcw, size: 16),
                    label: const Text('Try Again'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(46),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: onBack,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(44),
                    ),
                    child: const Text('Back to Settings'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _NotificationLoadingSkeleton extends StatelessWidget {
  const _NotificationLoadingSkeleton({
    required this.isDark,
    required this.borderColor,
    required this.surfaceColor,
    required this.onBack,
  });

  final bool isDark;
  final Color borderColor;
  final Color surfaceColor;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final shimmer =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: _SquareIconButton(
                    icon: Icons.arrow_back_rounded,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    onTap: onBack,
                  ),
                ),
                Text(
                  'Notifications',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Container(
                height: 120,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0A6B60)
                      : const Color(0xFF087F72),
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                height: 76,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: shimmer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Container(
                                height: 14,
                                decoration: BoxDecoration(
                                  color: shimmer,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i != 3) Divider(height: 1, color: borderColor),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
