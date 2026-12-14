import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';

class SupportCategorySpec {
  const SupportCategorySpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.issueTypes,
    required this.suggestedGuideIds,
  });

  final String id;
  final String title;
  final String subtitle;
  final List<String> issueTypes;
  final List<String> suggestedGuideIds;
}

class ContactSupportCatalog {
  ContactSupportCatalog._();

  static const int maxSubjectLength = 100;
  static const int minSubjectLength = 5;
  static const int maxDescriptionLength = 2000;
  static const int minDescriptionLength = 20;
  static const int maxAttachments = 3;
  static const int maxFileBytes = 5 * 1024 * 1024;

  static const List<SupportCategorySpec> categories = [
    SupportCategorySpec(
      id: 'account_profile',
      title: 'Account & Profile',
      subtitle: 'Get help updating your personal information.',
      issueTypes: [
        'Profile picture issue',
        'Update phone or details',
        'Change email address',
        'Emergency contact update',
      ],
      suggestedGuideIds: [
        'guide_change_email',
        'guide_getting_started',
        'guide_account_security',
      ],
    ),
    SupportCategorySpec(
      id: 'login_auth',
      title: 'Login & Authentication',
      subtitle: 'Get help with sign-in and account recovery.',
      issueTypes: [
        'Unable to sign in',
        'Password reset issue',
        'Google Sign-In problem',
        'Verification email not received',
      ],
      suggestedGuideIds: [
        'guide_reset_password',
        'guide_change_pw_security',
        'guide_account_security',
      ],
    ),
    SupportCategorySpec(
      id: 'privacy_security',
      title: 'Privacy & Security',
      subtitle: 'Data exports, App Lock and account privacy.',
      issueTypes: [
        'Download my data archive',
        'App Lock & biometrics',
        'Session or device concern',
        'Account deletion request',
      ],
      suggestedGuideIds: [
        'guide_privacy_settings',
        'guide_account_security',
        'guide_reset_password',
      ],
    ),
    SupportCategorySpec(
      id: 'technical_issues',
      title: 'Technical Issues',
      subtitle: 'Report application errors or unexpected behavior.',
      issueTypes: [
        'App crash or freeze',
        'Video consultation audio/video',
        'Document upload error',
        'Notification timing bug',
      ],
      suggestedGuideIds: [
        'guide_notif_prefs',
        'guide_getting_started',
      ],
    ),
  ];
}

class SupportAttachmentItem {
  const SupportAttachmentItem({
    required this.name,
    required this.extensionLabel,
    required this.sizeBytes,
    this.bytes,
    this.errorMessage,
  });

  final String name;
  final String extensionLabel;
  final int sizeBytes;
  final Uint8List? bytes;
  final String? errorMessage;

  bool get hasError => errorMessage != null;

  String get formattedSize {
    if (sizeBytes >= 1024 * 1024) {
      return '${(sizeBytes / (1024 * 1024)).toStringAsFixed(1)} MB · $extensionLabel';
    }
    final kb = (sizeBytes / 1024).clamp(1, 1023).round();
    return '$kb KB · $extensionLabel';
  }
}

class ContactSupportStrings {
  const ContactSupportStrings({
    required this.appBarTitle,
    required this.cancel,
    required this.heroEyebrow,
    required this.heroTitle,
    required this.heroSubtitle,
    required this.categoryLabel,
    required this.subjectLabel,
    required this.subjectHint,
    required this.descriptionLabel,
    required this.submitRequest,
  });

  final String appBarTitle;
  final String cancel;
  final String heroEyebrow;
  final String heroTitle;
  final String heroSubtitle;
  final String categoryLabel;
  final String subjectLabel;
  final String subjectHint;
  final String descriptionLabel;
  final String submitRequest;

  static ContactSupportStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const ContactSupportStrings(
        appBarTitle: 'సపోర్ట్‌ను సంప్రదించండి',
        cancel: 'రద్దు',
        heroEyebrow: 'మేము సహాయం చేయడానికి సిద్ధంగా ఉన్నాము',
        heroTitle: 'మేము మీకు ఎలా సహాయం చేయగలము?',
        heroSubtitle:
            'మీకు ఏ సహాయం కావాలో మాకు తెలియజేయండి మరియు సపోర్ట్ అభ్యర్థనను పంపండి.',
        categoryLabel: 'సపోర్ట్ వర్గం',
        subjectLabel: 'విషయం',
        subjectHint: 'మీ సమస్యను సంక్షిప్తంగా వివరించండి',
        descriptionLabel: 'మీ సమస్యను వివరించండి',
        submitRequest: 'సపోర్ట్ అభ్యర్థన పంపండి',
      );
    }
    if (lang == 'Hindi') {
      return const ContactSupportStrings(
        appBarTitle: 'सहायता से संपर्क करें',
        cancel: 'रद्द करें',
        heroEyebrow: 'हम मदद के लिए यहाँ हैं',
        heroTitle: 'हम आपकी कैसे मदद कर सकते हैं?',
        heroSubtitle:
            'हमें बताएं कि आपको किस मदद की आवश्यकता है, और सपोर्ट अनुरोध सबमिट करें।',
        categoryLabel: 'सहायता श्रेणी',
        subjectLabel: 'विषय',
        subjectHint: 'अपनी समस्या संक्षेप में बताएं',
        descriptionLabel: 'अपनी समस्या का विवरण दें',
        submitRequest: 'सपोर्ट अनुरोध भेजें',
      );
    }
    return const ContactSupportStrings(
      appBarTitle: 'Contact Support',
      cancel: 'Cancel',
      heroEyebrow: "WE'RE HERE TO HELP",
      heroTitle: 'How can we help you?',
      heroSubtitle:
          'Tell us what you need help with, and submit a support request.',
      categoryLabel: 'Support Category',
      subjectLabel: 'Subject',
      subjectHint: 'Briefly describe your issue',
      descriptionLabel: 'Describe Your Issue',
      submitRequest: 'Submit Support Request',
    );
  }
}

/// Device metadata detail screen opened from "Include device information".
class SupportDeviceInfoScreen extends StatelessWidget {
  const SupportDeviceInfoScreen({
    super.key,
    required this.osLabel,
    required this.deviceModel,
    required this.localeTag,
  });

  final String osLabel;
  final String deviceModel;
  final String localeTag;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    final rows = [
      ('Application version', '1.0.0'),
      ('Build number', '104'),
      ('Operating system', osLabel),
      ('Device model', deviceModel),
      ('Application locale', localeTag),
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: SizedBox(
                height: 44,
                child: Row(
                  children: [
                    Material(
                      color: surfaceColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: borderColor),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => Navigator.of(context).pop(),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(Icons.arrow_back, size: 20),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        'Device Information',
                        textAlign: TextAlign.center,
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Done',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < rows.length; i++) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 14,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                rows[i].$1,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: subtleText,
                                ),
                              ),
                            ),
                            Text(
                              rows[i].$2,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (i < rows.length - 1)
                        Divider(height: 1, color: borderColor),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen dark preview viewer for attached images or PDFs.
class SupportAttachmentLightbox extends StatelessWidget {
  const SupportAttachmentLightbox({
    super.key,
    required this.attachment,
  });

  final SupportAttachmentItem attachment;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0A141E),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Row(
                children: [
                  Material(
                    color: const Color(0xFF192634),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(context).pop(),
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          Icons.close_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      attachment.name,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: attachment.bytes != null &&
                          attachment.extensionLabel != 'PDF'
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: InteractiveViewer(
                            child: Image.memory(
                              attachment.bytes!,
                              fit: BoxFit.contain,
                            ),
                          ),
                        )
                      : Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            vertical: 34,
                            horizontal: 20,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                attachment.extensionLabel == 'PDF'
                                    ? LucideIcons.fileText
                                    : LucideIcons.image,
                                size: 34,
                                color: AppColors.error,
                              ),
                              const SizedBox(height: 10),
                              const Text(
                                'Attachment Preview',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 20),
              child: Text(
                attachment.formattedSize,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<SupportCategorySpec?> showSelectSupportCategorySheet(
  BuildContext context, {
  required SupportCategorySpec? selected,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  return showModalBottomSheet<SupportCategorySpec>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Select Support Category',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final cat in ContactSupportCatalog.categories) ...[
              Builder(
                builder: (context) {
                  final isSelected = selected?.id == cat.id;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(sheetCtx).pop(cat),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFDFF7F2))
                            : (isDark
                                ? AppColors.darkSurfaceAlt
                                : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? primaryColor.withValues(alpha: 0.4)
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  cat.title,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: isSelected ? primaryColor : null,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  cat.subtitle,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: subtleText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: isSelected ? primaryColor : subtleText,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    ),
  );
}

Future<String?> showSelectIssueTypeSheet(
  BuildContext context, {
  required SupportCategorySpec category,
  required String? selected,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Select Issue Type',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final issue in category.issueTypes) ...[
              Builder(
                builder: (context) {
                  final isSelected = selected == issue;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(sheetCtx).pop(issue),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFDFF7F2))
                            : (isDark
                                ? AppColors.darkSurfaceAlt
                                : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? primaryColor.withValues(alpha: 0.4)
                              : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              issue,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: isSelected ? primaryColor : null,
                              ),
                            ),
                          ),
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: isSelected ? primaryColor : subtleText,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 8),
            ],
          ],
        ),
      ),
    ),
  );
}

enum AttachmentPickSource { gallery, camera, samplePdf }

Future<AttachmentPickSource?> showAddAttachmentSourceSheet(
  BuildContext context,
) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

  Widget optionRow(IconData icon, String label, AttachmentPickSource src) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).pop(src),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(icon, size: 19, color: primaryColor),
            const SizedBox(width: 12),
            Text(
              label,
              style:
                  const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  return showModalBottomSheet<AttachmentPickSource>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Add Attachment',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color:
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  optionRow(
                    LucideIcons.image,
                    'Choose from Gallery',
                    AttachmentPickSource.gallery,
                  ),
                  Divider(height: 1, color: borderColor),
                  optionRow(
                    LucideIcons.camera,
                    'Take a Photo',
                    AttachmentPickSource.camera,
                  ),
                  Divider(height: 1, color: borderColor),
                  optionRow(
                    LucideIcons.folderOpen,
                    'Attach Sample PDF Summary',
                    AttachmentPickSource.samplePdf,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool> showReviewSupportRequestSheet(
  BuildContext context, {
  required String category,
  required String issueType,
  required String subject,
  required String attachmentSummary,
  required bool includeDeviceInfo,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final rows = [
    ('Category', category),
    ('Issue Type', issueType),
    ('Subject', subject),
    ('Attachments', attachmentSummary),
    ('Device Info', includeDeviceInfo ? 'Included' : 'Not included'),
  ];

  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Review Your Request',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color:
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 96,
                            child: Text(
                              rows[i].$1,
                              style: TextStyle(
                                fontSize: 12,
                                color: subtleText,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              rows[i].$2,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < rows.length - 1)
                      Divider(height: 1, color: borderColor),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              child: const Text('Confirm & Submit'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Continue Editing'),
            ),
          ],
        ),
      ),
    ),
  );
  return result == true;
}

Future<bool> showDiscardSupportRequestSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Discard your support request?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Your unsaved information and selected attachments will be removed.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.error,
                foregroundColor: Colors.white,
              ),
              child: const Text('Discard Request'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
              ),
              child: const Text('Keep Editing'),
            ),
          ],
        ),
      ),
    ),
  );
  return result == true;
}
