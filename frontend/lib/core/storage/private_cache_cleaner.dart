import 'package:shared_preferences/shared_preferences.dart';

/// Clears all user-specific / sensitive local caches on logout or account
/// deletion while retaining device-level appearance and language preferences.
Future<void> clearPrivateUserCaches() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    const exactPrivateKeys = <String>{
      'healora_auth_provider',
      'healora_privacy_prefs_v1',
      'healora_privacy_history_v1',
      'healora_data_exports_v1',
      'healora_local_cache_mb_v1',
      'healora_notif_prefs_v1',
      'healora_appt_reminders',
      'healora_med_reminders',
      'healora_biometric_lock',
      'healora_auto_lock_timing',
      'healora_recent_support_tickets_v1',
      'healora_open_tickets_count_v1',
      'healora_faq_feedback_v1',
      'healora_article_feedback_v1',
      'healora_recent_searches',
      'healora_recent_quick_actions',
      'healora_remember_me',
      'healora_recovery_email',
      'mediconnect_cached_patient_v1',
      'mediconnect_web_token_fallback',
    };
    const privatePrefixes = <String>[
      'healora_health_profile_',
      'healora_emergency_contacts_',
      'healora_saved_addresses_',
      'healora_recent_support_tickets',
      'healora_open_tickets_count',
      'healora_faq_feedback',
      'healora_article_feedback',
    ];

    final keys = prefs.getKeys().toList();
    for (final k in keys) {
      if (exactPrivateKeys.contains(k) ||
          privatePrefixes.any((prefix) => k.startsWith(prefix))) {
        await prefs.remove(k);
      }
    }
  } catch (_) {
    // Best-effort cleanup; never block sign-out.
  }
}
