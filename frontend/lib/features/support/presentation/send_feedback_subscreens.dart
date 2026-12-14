import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

class FeedbackTypeSpec {
  const FeedbackTypeSpec({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}

class FeedbackScreenshotItem {
  const FeedbackScreenshotItem({
    required this.name,
    required this.sizeLabel,
    required this.bytes,
    this.errorMessage,
  });

  final String name;
  final String sizeLabel;
  final Uint8List? bytes;
  final String? errorMessage;

  bool get hasError => errorMessage != null;
}

class SendFeedbackCatalog {
  SendFeedbackCatalog._();

  static const int maxSubjectLength = 100;
  static const int maxDetailsLength = 2000;
  static const int minDetailsLength = 10;
  static const int maxScreenshots = 3;
  static const int maxBytes = 5 * 1024 * 1024;

  static const List<FeedbackTypeSpec> feedbackTypes = [
    FeedbackTypeSpec(
      id: 'general',
      title: 'General Feedback',
      subtitle: 'Share your thoughts.',
      icon: LucideIcons.messageSquare,
    ),
    FeedbackTypeSpec(
      id: 'feature',
      title: 'Feature Request',
      subtitle: 'Suggest something new.',
      icon: LucideIcons.lightbulb,
    ),
    FeedbackTypeSpec(
      id: 'bug',
      title: 'Report a Bug',
      subtitle: "Tell us what isn't working.",
      icon: LucideIcons.bug,
    ),
    FeedbackTypeSpec(
      id: 'design',
      title: 'Design & Usability',
      subtitle: 'Improve the app experience.',
      icon: LucideIcons.layoutGrid,
    ),
    FeedbackTypeSpec(
      id: 'performance',
      title: 'Performance',
      subtitle: 'Report speed or loading issues.',
      icon: LucideIcons.gauge,
    ),
    FeedbackTypeSpec(
      id: 'compliment',
      title: 'Compliment',
      subtitle: 'Tell us what you love.',
      icon: LucideIcons.heart,
    ),
  ];

  static const List<String> modules = [
    'General Application',
    'Login & Registration',
    'Home Dashboard',
    'Doctor Discovery',
    'Appointments & Bookings',
    'Medical Records',
    'Medications & Reminders',
    'Online Consultations',
    'Payments',
    'Profile & Settings',
    'Notifications',
    'Other',
  ];
}

class SendFeedbackStrings {
  const SendFeedbackStrings({
    required this.appBarTitle,
    required this.heroEyebrow,
    required this.heroTitle,
    required this.heroSubtitle,
    required this.experienceTitle,
    required this.experienceSubtitle,
    required this.shareTitle,
    required this.moduleTitle,
    required this.moduleHint,
    required this.subjectLabel,
    required this.subjectHint,
    required this.detailsLabel,
    required this.detailsHint,
    required this.submitCta,
    required this.cancelCta,
  });

  final String appBarTitle;
  final String heroEyebrow;
  final String heroTitle;
  final String heroSubtitle;
  final String experienceTitle;
  final String experienceSubtitle;
  final String shareTitle;
  final String moduleTitle;
  final String moduleHint;
  final String subjectLabel;
  final String subjectHint;
  final String detailsLabel;
  final String detailsHint;
  final String submitCta;
  final String cancelCta;

  static SendFeedbackStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const SendFeedbackStrings(
        appBarTitle: 'అభిప్రాయాన్ని పంపండి',
        heroEyebrow: 'మీ అభిప్రాయం మాకు విలువైనది',
        heroTitle: 'హీలోరాను మరింత మెరుగుపరచండి.',
        heroSubtitle:
            'మీ అభిప్రాయం మరింత సులభమైన, స్మార్ట్ ఆరోగ్య అనుభవాన్ని నిర్మించడంలో మాకు సహాయపడుతుంది.',
        experienceTitle: 'హీలోరాతో మీ అనుభవం ఎలా ఉంది?',
        experienceSubtitle: 'యాప్‌ను ఉపయోగించడం గురించి మీ అభిప్రాయాన్ని చెప్పండి.',
        shareTitle: 'మీరు ఏమి పంచుకోవాలనుకుంటున్నారు?',
        moduleTitle: 'హీలోరాలో ఏ భాగం?',
        moduleHint: 'ఒక మాడ్యూల్ ఎంచుకోండి',
        subjectLabel: 'విషయం',
        subjectHint: 'మీ అభిప్రాయాన్ని సంక్షిప్తంగా రాయండి',
        detailsLabel: 'మరింత చెప్పండి',
        detailsHint: 'మీ అనుభవం, ఆలోచనలు లేదా సూచనలను పంచుకోండి...',
        submitCta: 'అభిప్రాయాన్ని పంపండి',
        cancelCta: 'రద్దు',
      );
    }
    if (lang == 'Hindi') {
      return const SendFeedbackStrings(
        appBarTitle: 'प्रतिक्रिया भेजें',
        heroEyebrow: 'हम आपकी राय को महत्व देते हैं',
        heroTitle: 'हीलोरा को बेहतर बनाने में मदद करें।',
        heroSubtitle:
            'आपकी प्रतिक्रिया हमें एक सरल, स्मार्ट और अधिक मददगार स्वास्थ्य अनुभव बनाने में मदद करती है।',
        experienceTitle: 'हीलोरा के साथ आपका अनुभव कैसा है?',
        experienceSubtitle: 'हमें बताएं कि ऐप का उपयोग करके आपको कैसा लगता है।',
        shareTitle: 'आप क्या साझा करना चाहेंगे?',
        moduleTitle: 'हीलोरा का कौन सा हिस्सा?',
        moduleHint: 'एक मॉड्यूल चुनें',
        subjectLabel: 'विषय',
        subjectHint: 'अपनी प्रतिक्रिया संक्षेप में लिखें',
        detailsLabel: 'और बताएं',
        detailsHint: 'अपना अनुभव, विचार या सुझाव साझा करें...',
        submitCta: 'प्रतिक्रिया भेजें',
        cancelCta: 'रद्द करें',
      );
    }
    return const SendFeedbackStrings(
      appBarTitle: 'Send Feedback',
      heroEyebrow: 'WE VALUE YOUR OPINION',
      heroTitle: 'Help us make Healora better.',
      heroSubtitle:
          'Your feedback helps us create a simpler, smarter and more helpful healthcare experience.',
      experienceTitle: "How's your experience with Healora?",
      experienceSubtitle: 'Tell us how you feel about using the app.',
      shareTitle: 'What would you like to share?',
      moduleTitle: 'Which part of Healora?',
      moduleHint: 'Select a module',
      subjectLabel: 'Subject',
      subjectHint: 'Summarize your feedback',
      detailsLabel: 'Tell us more',
      detailsHint: 'Share your experience, ideas or suggestions...',
      submitCta: 'Submit Feedback',
      cancelCta: 'Cancel',
    );
  }
}

/// Full-screen dark preview lightbox for feedback screenshots.
class FeedbackScreenshotLightbox extends StatelessWidget {
  const FeedbackScreenshotLightbox({
    super.key,
    required this.item,
    required this.onDelete,
  });

  final FeedbackScreenshotItem item;
  final VoidCallback onDelete;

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
                      item.name,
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
                  Material(
                    color: const Color(0xFF192634),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.of(context).pop();
                        onDelete();
                      },
                      child: const SizedBox(
                        width: 40,
                        height: 40,
                        child: Icon(
                          LucideIcons.trash2,
                          color: AppColors.error,
                          size: 18,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: item.bytes != null
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: InteractiveViewer(
                            child: Image.memory(
                              item.bytes!,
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
                            color: const Color(0xFF192634),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.secondary
                                      .withValues(alpha: 0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  LucideIcons.image,
                                  size: 20,
                                  color: AppColors.secondary,
                                ),
                              ),
                              const SizedBox(height: 12),
                              Text(
                                item.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.sizeLabel,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.68),
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> showFeedbackModuleSheet(
  BuildContext context, {
  required String? selected,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.65,
      maxChildSize: 0.88,
      minChildSize: 0.4,
      builder: (_, scrollCtrl) => SafeArea(
        top: false,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Which part of Healora?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                itemCount: SendFeedbackCatalog.modules.length,
                separatorBuilder: (_, __) => const SizedBox(height: 6),
                itemBuilder: (_, idx) {
                  final mod = SendFeedbackCatalog.modules[idx];
                  final isSel = mod == selected;
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(sheetCtx).pop(mod),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: isSel
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFDFF7F2))
                            : (isDark
                                ? AppColors.darkSurfaceAlt
                                : const Color(0xFFF8FAFC)),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSel ? primaryColor : borderColor,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              mod,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight:
                                    isSel ? FontWeight.w700 : FontWeight.w500,
                                color: isSel ? primaryColor : null,
                              ),
                            ),
                          ),
                          if (isSel)
                            Icon(
                              LucideIcons.check,
                              size: 17,
                              color: primaryColor,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

enum FeedbackScreenshotSource { camera, gallery, demoSample }

Future<FeedbackScreenshotSource?> showAddFeedbackScreenshotSheet(
  BuildContext context,
) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

  Widget option(IconData icon, String label, FeedbackScreenshotSource src) {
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

  return showModalBottomSheet<FeedbackScreenshotSource>(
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
              'Add Screenshot',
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
                  option(
                    LucideIcons.camera,
                    'Take Photo',
                    FeedbackScreenshotSource.camera,
                  ),
                  Divider(height: 1, color: borderColor),
                  option(
                    LucideIcons.image,
                    'Choose from Gallery',
                    FeedbackScreenshotSource.gallery,
                  ),
                  Divider(height: 1, color: borderColor),
                  option(
                    LucideIcons.folderOpen,
                    'Attach Sample Screenshot',
                    FeedbackScreenshotSource.demoSample,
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

Future<bool> showDiscardFeedbackSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final res = await showModalBottomSheet<bool>(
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
            const SizedBox(height: 16),
            const Text(
              'Discard your feedback?',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'If you go back now, your feedback and any screenshots will be removed.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Keep Editing'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Discard Feedback'),
            ),
          ],
        ),
      ),
    ),
  );
  return res == true;
}
