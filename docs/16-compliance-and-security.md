# 16 — Healthcare Compliance & Security Notes

> [!CAUTION]
> **Critical Compliance Notice:** MediConnect v1 is a local/mock-backed MVP intended for architectural validation and UI/UX demonstration. **Do not deploy v1 with real patient data (PHI).**

## 1. Regulatory Frameworks Applicable in Production
- **HIPAA (US):** Governs Protected Health Information (PHI) confidentiality, integrity, and availability; requires Business Associate Agreements (BAAs) with cloud, video, and notification vendors.
- **GDPR (EU/UK):** Special-category health data (Article 9) requires explicit patient consent, data minimization, right to access/export, and erasure workflows.
- **DPDP Act (India) / Local Health Privacy Laws:** Requires purpose-limited consent, breach notification, and localization/transfer safeguards where applicable.

## 2. Gaps in v1 MVP (Flagged Intentionally)
1. **Token vs. Preference Storage Separation:** Auth session tokens are isolated behind `TokenStorage` (`FlutterSecureStorage` in production; `InMemoryTokenStorage` in mock tests) rather than stored in plain `SharedPreferences` (which holds only non-sensitive UI flags such as onboarding completion and theme mode). Production still requires encrypted local offline storage (SQLCipher) for cached PHI records.
2. **No Real Identity Verification / MFA:** Demo sign-in bypasses authentication. Production requires OIDC/OAuth2 + MFA + short-lived access tokens + automatic inactivity timeout (e.g., 15 minutes).
3. **Simulated Consultation Room:** No real media encryption or signaling occurs in v1. Production requires end-to-end encrypted SRTP/DTLS WebRTC rooms with ephemeral signed tokens and no unencrypted media recording on device.
4. **No Immutable Audit Trail:** Production backends must record every read/write/export of PHI (`patientId`, `actorId`, `timestamp`, `action`, `resourceId`) in tamper-evident audit logs.
5. **Screenshot & Background Privacy:** Production builds should obscure sensitive PHI screens in the OS app switcher (`FLAG_SECURE` on Android, privacy blur overlay on iOS `AppLifecycleState.inactive`).
6. **Transport Security:** Enforce HTTPS/TLS 1.3 with certificate pinning (`SHA-256` SPKI pins) for all API traffic.
