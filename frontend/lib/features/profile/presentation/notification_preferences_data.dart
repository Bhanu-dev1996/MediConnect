import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum DeviceNotificationPermission {
  allowed,
  prompt,
  disabled,
  unsupported,
}

/// Persisted patient notification preferences, timing intervals, channels,
/// quiet hours schedule, and privacy lock-screen preview settings.
class NotificationPreferencesData {
  const NotificationPreferencesData({
    this.appointmentReminders = true,
    this.appointmentIntervals = const ['24h', '1h'],
    this.medicationReminders = true,
    this.consultationReminders = true,
    this.consultationIntervals = const ['15m'],
    this.healthCheckInReminders = false,
    this.bookingUpdates = true,
    this.medicalRecordUpdates = true,
    this.healthArticlesTips = false,
    this.offersAnnouncements = false,
    this.inAppNotifications = true,
    this.pushNotifications = false,
    this.emailNotifications = false,
    this.doNotDisturb = false,
    this.quietStartMinutes = 22 * 60,
    this.quietEndMinutes = 7 * 60,
    this.quietDays = const [1, 2, 3, 4, 5, 6, 7],
    this.showNotificationPreviews = false,
  });

  static const String storageKey = 'healora_notif_prefs_v1';
  static const String apptRemPrefKey = 'healora_appt_reminders';
  static const String medRemPrefKey = 'healora_med_reminders';

  static const List<({String id, String label, bool recommended})>
      appointmentIntervalOptions = [
    (id: '48h', label: '48 hours before', recommended: false),
    (id: '24h', label: '24 hours before', recommended: false),
    (id: '12h', label: '12 hours before', recommended: false),
    (id: '2h', label: '2 hours before', recommended: false),
    (id: '1h', label: '1 hour before', recommended: false),
    (id: '30m', label: '30 minutes before', recommended: false),
    (id: '15m', label: '15 minutes before', recommended: false),
  ];

  static const List<({String id, String label, bool recommended})>
      consultationIntervalOptions = [
    (id: '1h', label: '1 hour before', recommended: false),
    (id: '30m', label: '30 minutes before', recommended: false),
    (id: '15m', label: '15 minutes before', recommended: true),
    (id: '5m', label: '5 minutes before', recommended: false),
  ];

  static const List<({int day, String label})> weekDays = [
    (day: 1, label: 'Mon'),
    (day: 2, label: 'Tue'),
    (day: 3, label: 'Wed'),
    (day: 4, label: 'Thu'),
    (day: 5, label: 'Fri'),
    (day: 6, label: 'Sat'),
    (day: 7, label: 'Sun'),
  ];

  factory NotificationPreferencesData.recommendedDefaults() =>
      const NotificationPreferencesData();

  final bool appointmentReminders;
  final List<String> appointmentIntervals;
  final bool medicationReminders;
  final bool consultationReminders;
  final List<String> consultationIntervals;
  final bool healthCheckInReminders;
  final bool bookingUpdates;
  final bool medicalRecordUpdates;
  final bool healthArticlesTips;
  final bool offersAnnouncements;
  final bool inAppNotifications;
  final bool pushNotifications;
  final bool emailNotifications;
  final bool doNotDisturb;
  final int quietStartMinutes;
  final int quietEndMinutes;
  final List<int> quietDays;
  final bool showNotificationPreviews;

  int get enabledCategoryCount {
    var count = 0;
    if (appointmentReminders) count++;
    if (medicationReminders) count++;
    if (consultationReminders) count++;
    if (healthCheckInReminders) count++;
    if (bookingUpdates) count++;
    if (medicalRecordUpdates) count++;
    if (healthArticlesTips) count++;
    if (offersAnnouncements) count++;
    return count;
  }

  bool get allDeliveryChannelsOff =>
      !inAppNotifications && !pushNotifications && !emailNotifications;

  String get formattedAppointmentIntervals => _formatSelectedIntervals(
        appointmentIntervals,
        appointmentIntervalOptions,
        fallback: '24 hours before',
      );

  String get formattedConsultationIntervals => _formatSelectedIntervals(
        consultationIntervals,
        consultationIntervalOptions,
        fallback: '15 minutes before',
      );

  String get formattedQuietDays {
    final sorted = [...quietDays]..sort();
    if (sorted.length == 7) return 'Every Day';
    if (listEquals(sorted, const [1, 2, 3, 4, 5])) return 'Weekdays';
    if (listEquals(sorted, const [6, 7])) return 'Weekends';
    return sorted
        .map((d) => weekDays.firstWhere((w) => w.day == d).label)
        .join(', ');
  }

  static String formatMinutes(int totalMinutes) {
    final normalized = totalMinutes % (24 * 60);
    final hour24 = normalized ~/ 60;
    final minute = normalized % 60;
    final period = hour24 >= 12 ? 'PM' : 'AM';
    final hour12 = switch (hour24 % 12) {
      0 => 12,
      final h => h,
    };
    final minStr = minute.toString().padLeft(2, '0');
    return '$hour12:$minStr $period';
  }

  static String _formatSelectedIntervals(
    List<String> selected,
    List<({String id, String label, bool recommended})> options, {
    required String fallback,
  }) {
    final labels = <String>[];
    for (final opt in options) {
      if (selected.contains(opt.id)) {
        labels.add(opt.label);
      }
    }
    if (labels.isEmpty) return fallback;
    if (labels.length == 1) return labels.first;
    if (labels.length == 2) return '${labels[0]} and ${labels[1]}';
    return '${labels.sublist(0, labels.length - 1).join(', ')} and ${labels.last}';
  }

  NotificationPreferencesData copyWith({
    bool? appointmentReminders,
    List<String>? appointmentIntervals,
    bool? medicationReminders,
    bool? consultationReminders,
    List<String>? consultationIntervals,
    bool? healthCheckInReminders,
    bool? bookingUpdates,
    bool? medicalRecordUpdates,
    bool? healthArticlesTips,
    bool? offersAnnouncements,
    bool? inAppNotifications,
    bool? pushNotifications,
    bool? emailNotifications,
    bool? doNotDisturb,
    int? quietStartMinutes,
    int? quietEndMinutes,
    List<int>? quietDays,
    bool? showNotificationPreviews,
  }) {
    return NotificationPreferencesData(
      appointmentReminders: appointmentReminders ?? this.appointmentReminders,
      appointmentIntervals: appointmentIntervals ?? this.appointmentIntervals,
      medicationReminders: medicationReminders ?? this.medicationReminders,
      consultationReminders:
          consultationReminders ?? this.consultationReminders,
      consultationIntervals:
          consultationIntervals ?? this.consultationIntervals,
      healthCheckInReminders:
          healthCheckInReminders ?? this.healthCheckInReminders,
      bookingUpdates: bookingUpdates ?? this.bookingUpdates,
      medicalRecordUpdates: medicalRecordUpdates ?? this.medicalRecordUpdates,
      healthArticlesTips: healthArticlesTips ?? this.healthArticlesTips,
      offersAnnouncements: offersAnnouncements ?? this.offersAnnouncements,
      inAppNotifications: inAppNotifications ?? this.inAppNotifications,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      emailNotifications: emailNotifications ?? this.emailNotifications,
      doNotDisturb: doNotDisturb ?? this.doNotDisturb,
      quietStartMinutes: quietStartMinutes ?? this.quietStartMinutes,
      quietEndMinutes: quietEndMinutes ?? this.quietEndMinutes,
      quietDays: quietDays ?? this.quietDays,
      showNotificationPreviews:
          showNotificationPreviews ?? this.showNotificationPreviews,
    );
  }

  Map<String, dynamic> toJson() => {
        'appointmentReminders': appointmentReminders,
        'appointmentIntervals': appointmentIntervals,
        'medicationReminders': medicationReminders,
        'consultationReminders': consultationReminders,
        'consultationIntervals': consultationIntervals,
        'healthCheckInReminders': healthCheckInReminders,
        'bookingUpdates': bookingUpdates,
        'medicalRecordUpdates': medicalRecordUpdates,
        'healthArticlesTips': healthArticlesTips,
        'offersAnnouncements': offersAnnouncements,
        'inAppNotifications': inAppNotifications,
        'pushNotifications': pushNotifications,
        'emailNotifications': emailNotifications,
        'doNotDisturb': doNotDisturb,
        'quietStartMinutes': quietStartMinutes,
        'quietEndMinutes': quietEndMinutes,
        'quietDays': quietDays,
        'showNotificationPreviews': showNotificationPreviews,
      };

  factory NotificationPreferencesData.fromJson(Map<String, dynamic> json) {
    List<String> parseStrings(dynamic raw, List<String> fallback) {
      if (raw is List) {
        final items = raw.whereType<String>().toList();
        if (items.isNotEmpty) return items;
      }
      return fallback;
    }

    List<int> parseDays(dynamic raw) {
      if (raw is List) {
        final items =
            raw.whereType<int>().where((d) => d >= 1 && d <= 7).toList();
        if (items.isNotEmpty) return items;
      }
      return const [1, 2, 3, 4, 5, 6, 7];
    }

    return NotificationPreferencesData(
      appointmentReminders: (json['appointmentReminders'] as bool?) ?? true,
      appointmentIntervals:
          parseStrings(json['appointmentIntervals'], const ['24h', '1h']),
      medicationReminders: (json['medicationReminders'] as bool?) ?? true,
      consultationReminders: (json['consultationReminders'] as bool?) ?? true,
      consultationIntervals:
          parseStrings(json['consultationIntervals'], const ['15m']),
      healthCheckInReminders:
          (json['healthCheckInReminders'] as bool?) ?? false,
      bookingUpdates: (json['bookingUpdates'] as bool?) ?? true,
      medicalRecordUpdates: (json['medicalRecordUpdates'] as bool?) ?? true,
      healthArticlesTips: (json['healthArticlesTips'] as bool?) ?? false,
      offersAnnouncements: (json['offersAnnouncements'] as bool?) ?? false,
      inAppNotifications: (json['inAppNotifications'] as bool?) ?? true,
      pushNotifications: (json['pushNotifications'] as bool?) ?? false,
      emailNotifications: (json['emailNotifications'] as bool?) ?? false,
      doNotDisturb: (json['doNotDisturb'] as bool?) ?? false,
      quietStartMinutes: (json['quietStartMinutes'] as int?) ?? (22 * 60),
      quietEndMinutes: (json['quietEndMinutes'] as int?) ?? (7 * 60),
      quietDays: parseDays(json['quietDays']),
      showNotificationPreviews:
          (json['showNotificationPreviews'] as bool?) ?? false,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NotificationPreferencesData &&
        other.appointmentReminders == appointmentReminders &&
        listEquals(other.appointmentIntervals, appointmentIntervals) &&
        other.medicationReminders == medicationReminders &&
        other.consultationReminders == consultationReminders &&
        listEquals(other.consultationIntervals, consultationIntervals) &&
        other.healthCheckInReminders == healthCheckInReminders &&
        other.bookingUpdates == bookingUpdates &&
        other.medicalRecordUpdates == medicalRecordUpdates &&
        other.healthArticlesTips == healthArticlesTips &&
        other.offersAnnouncements == offersAnnouncements &&
        other.inAppNotifications == inAppNotifications &&
        other.pushNotifications == pushNotifications &&
        other.emailNotifications == emailNotifications &&
        other.doNotDisturb == doNotDisturb &&
        other.quietStartMinutes == quietStartMinutes &&
        other.quietEndMinutes == quietEndMinutes &&
        listEquals(other.quietDays, quietDays) &&
        other.showNotificationPreviews == showNotificationPreviews;
  }

  @override
  int get hashCode => Object.hash(
        appointmentReminders,
        Object.hashAll(appointmentIntervals),
        medicationReminders,
        consultationReminders,
        Object.hashAll(consultationIntervals),
        healthCheckInReminders,
        bookingUpdates,
        medicalRecordUpdates,
        healthArticlesTips,
        offersAnnouncements,
        inAppNotifications,
        pushNotifications,
        emailNotifications,
        doNotDisturb,
        quietStartMinutes,
        quietEndMinutes,
        Object.hashAll(quietDays),
        showNotificationPreviews,
      );
}

Future<NotificationPreferencesData> loadLocalNotificationPreferences() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(NotificationPreferencesData.storageKey);
  if (raw != null && raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return NotificationPreferencesData.fromJson(decoded);
      }
    } catch (_) {
      // Fall back to scalar keys / defaults if stored JSON is malformed.
    }
  }
  return NotificationPreferencesData(
    appointmentReminders:
        prefs.getBool(NotificationPreferencesData.apptRemPrefKey) ?? true,
    medicationReminders:
        prefs.getBool(NotificationPreferencesData.medRemPrefKey) ?? true,
  );
}

Future<void> saveLocalNotificationPreferences(
  NotificationPreferencesData data,
) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    NotificationPreferencesData.storageKey,
    jsonEncode(data.toJson()),
  );
  await prefs.setBool(
    NotificationPreferencesData.apptRemPrefKey,
    data.appointmentReminders,
  );
  await prefs.setBool(
    NotificationPreferencesData.medRemPrefKey,
    data.medicationReminders,
  );
}
