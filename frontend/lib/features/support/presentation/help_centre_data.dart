import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HelpTopicItem {
  const HelpTopicItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.articleCount,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final int articleCount;
  final IconData icon;
}

class HelpArticleStep {
  const HelpArticleStep({
    required this.title,
    required this.description,
    this.previewKind,
    this.previewCaption,
  });

  final String title;
  final String description;
  final String? previewKind; // e.g. 'login_forgot_password'
  final String? previewCaption;
}

enum HelpCalloutTone { info, security, important }

class HelpArticleCallout {
  const HelpArticleCallout({
    required this.tone,
    required this.title,
    required this.body,
  });

  final HelpCalloutTone tone;
  final String title;
  final String body;
}

class HelpArticleTroubleItem {
  const HelpArticleTroubleItem({
    required this.question,
    required this.answer,
  });

  final String question;
  final String answer;
}

class HelpGuideItem {
  const HelpGuideItem({
    required this.id,
    required this.topicId,
    required this.topicLabel,
    required this.readTime,
    required this.title,
    required this.summary,
    required this.body,
    this.updatedAt = '14 Dec 2026',
    this.introParagraphs = const [],
    this.beforeYouBegin = const [],
    this.steps = const [],
    this.callouts = const [],
    this.troubleshooting = const [],
    this.primaryActionLabel,
    this.primaryActionRoute,
    this.secondaryActionLabel,
    this.secondaryActionRoute,
    this.relatedFaqIds = const [],
    this.relatedGuideIds = const [],
  });

  final String id;
  final String topicId;
  final String topicLabel;
  final String readTime;
  final String title;
  final String summary;
  final String body;
  final String updatedAt;
  final List<String> introParagraphs;
  final List<String> beforeYouBegin;
  final List<HelpArticleStep> steps;
  final List<HelpArticleCallout> callouts;
  final List<HelpArticleTroubleItem> troubleshooting;
  final String? primaryActionLabel;
  final String? primaryActionRoute;
  final String? secondaryActionLabel;
  final String? secondaryActionRoute;
  final List<String> relatedFaqIds;
  final List<String> relatedGuideIds;
}

class HelpFaqEntry {
  const HelpFaqEntry({
    required this.id,
    required this.topicId,
    required this.topicLabel,
    required this.question,
    required this.answer,
    this.relatedGuideId,
    this.actionLabel,
    this.actionRoute,
    this.questionTe,
    this.answerTe,
    this.questionHi,
    this.answerHi,
  });

  final String id;
  final String topicId;
  final String topicLabel;
  final String question;
  final String answer;
  final String? relatedGuideId;
  final String? actionLabel;
  final String? actionRoute;
  final String? questionTe;
  final String? answerTe;
  final String? questionHi;
  final String? answerHi;

  bool hasTranslationFor(String lang) {
    if (lang == 'Telugu') {
      return questionTe != null && answerTe != null;
    }
    if (lang == 'Hindi') {
      return questionHi != null && answerHi != null;
    }
    return true;
  }

  String localizedQuestion(String lang) {
    if (lang == 'Telugu' && questionTe != null) return questionTe!;
    if (lang == 'Hindi' && questionHi != null) return questionHi!;
    return question;
  }

  String localizedAnswer(String lang) {
    if (lang == 'Telugu' && answerTe != null) return answerTe!;
    if (lang == 'Hindi' && answerHi != null) return answerHi!;
    return answer;
  }
}

class RecentSupportRequest {
  const RecentSupportRequest({
    required this.id,
    required this.subject,
    required this.status,
    required this.updatedAt,
    this.category = 'Account & Profile',
    this.issueType,
    this.message = '',
    this.lastSnippet = '',
    this.unreadReplies = 0,
    this.attachmentCount = 0,
    this.updatedEpochMs = 0,
    this.createdEpochMs = 0,
  });

  final String id;
  final String subject;
  final String status; // 'Open', 'In Progress', 'Awaiting You', 'Resolved', 'Closed'
  final String updatedAt;
  final String category;
  final String? issueType;
  final String message;
  final String lastSnippet;
  final int unreadReplies;
  final int attachmentCount;
  final int updatedEpochMs;
  final int createdEpochMs;

  bool get isActive =>
      status == 'Open' || status == 'In Progress' || status == 'Awaiting You';

  bool get isCompleted => status == 'Resolved' || status == 'Closed';

  RecentSupportRequest copyWith({
    String? status,
    String? updatedAt,
    String? lastSnippet,
    int? unreadReplies,
    int? updatedEpochMs,
    String? message,
  }) {
    return RecentSupportRequest(
      id: id,
      subject: subject,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      category: category,
      issueType: issueType,
      message: message ?? this.message,
      lastSnippet: lastSnippet ?? this.lastSnippet,
      unreadReplies: unreadReplies ?? this.unreadReplies,
      attachmentCount: attachmentCount,
      updatedEpochMs: updatedEpochMs ?? this.updatedEpochMs,
      createdEpochMs: createdEpochMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subject': subject,
        'status': status,
        'updatedAt': updatedAt,
        'category': category,
        'issueType': issueType,
        'message': message,
        'lastSnippet': lastSnippet,
        'unreadReplies': unreadReplies,
        'attachmentCount': attachmentCount,
        'updatedEpochMs': updatedEpochMs,
        'createdEpochMs': createdEpochMs,
      };

  factory RecentSupportRequest.fromJson(Map<String, dynamic> json) {
    return RecentSupportRequest(
      id: (json['id'] as String?) ?? 'HLR-2026-000124',
      subject: (json['subject'] as String?) ?? 'Support Request',
      status: (json['status'] as String?) ?? 'Open',
      updatedAt: (json['updatedAt'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'Account & Profile',
      issueType: json['issueType'] as String?,
      message: (json['message'] as String?) ?? '',
      lastSnippet: (json['lastSnippet'] as String?) ?? '',
      unreadReplies: (json['unreadReplies'] as int?) ?? 0,
      attachmentCount: (json['attachmentCount'] as int?) ?? 0,
      updatedEpochMs: (json['updatedEpochMs'] as int?) ?? 0,
      createdEpochMs: (json['createdEpochMs'] as int?) ?? 0,
    );
  }
}

class HelpCentreCatalog {
  HelpCentreCatalog._();

  static const String recentTicketsKey = 'healora_recent_tickets_v1';
  static const String openTicketsCountKey = 'healora_open_tickets_count';
  static const String faqFeedbackKey = 'healora_faq_feedback_v1';

  static const List<String> popularSearches = [
    'Book an appointment',
    'Reset my password',
    'Manage notifications',
    'Update my profile',
    'Download my data',
  ];

  static const List<HelpTopicItem> topics = [
    HelpTopicItem(
      id: 'getting_started',
      title: 'Getting Started',
      subtitle: 'Learn how to use Healora.',
      articleCount: 6,
      icon: LucideIcons.compass,
    ),
    HelpTopicItem(
      id: 'account_profile',
      title: 'Account & Profile',
      subtitle: 'Manage your personal information.',
      articleCount: 8,
      icon: LucideIcons.user,
    ),
    HelpTopicItem(
      id: 'appointments',
      title: 'Appointments & Bookings',
      subtitle: 'Manage your doctor appointments.',
      articleCount: 7,
      icon: LucideIcons.calendarCheck,
    ),
    HelpTopicItem(
      id: 'doctors',
      title: 'Doctors & Consultations',
      subtitle: 'Find doctors and manage consultations.',
      articleCount: 5,
      icon: LucideIcons.stethoscope,
    ),
    HelpTopicItem(
      id: 'records',
      title: 'Medical Records',
      subtitle: 'Manage your health documents.',
      articleCount: 6,
      icon: LucideIcons.folder,
    ),
    HelpTopicItem(
      id: 'medications',
      title: 'Medications & Reminders',
      subtitle: 'Manage medication schedules and reminders.',
      articleCount: 4,
      icon: LucideIcons.pill,
    ),
    HelpTopicItem(
      id: 'payments',
      title: 'Payments & Refunds',
      subtitle: 'Understand payments and transactions.',
      articleCount: 5,
      icon: LucideIcons.receipt,
    ),
    HelpTopicItem(
      id: 'privacy_security',
      title: 'Privacy & Security',
      subtitle: 'Keep your account and information secure.',
      articleCount: 9,
      icon: LucideIcons.shieldCheck,
    ),
    HelpTopicItem(
      id: 'technical',
      title: 'Technical Support',
      subtitle: 'Resolve common application issues.',
      articleCount: 5,
      icon: LucideIcons.wrench,
    ),
    HelpTopicItem(
      id: 'general',
      title: 'General Information',
      subtitle: 'Learn more about Healora.',
      articleCount: 4,
      icon: LucideIcons.info,
    ),
  ];

  static const List<HelpFaqEntry> popularFaqs = [
    HelpFaqEntry(
      id: 'faq_what_is_healora',
      topicId: 'getting_started',
      topicLabel: 'Getting Started',
      question: 'What is Healora?',
      answer:
          'Healora is a healthcare application concept designed to help patients discover healthcare services and manage their health information in one place. This portfolio version uses fictional data and simulated healthcare workflows.',
      relatedGuideId: 'guide_getting_started',
      questionTe: 'హీలోరా అంటే ఏమిటి?',
      answerTe:
          'హీలోరా అనేది రోగులు ఆరోగ్య సేవలను కనుగొనడానికి మరియు తమ ఆరోగ్య సమాచారాన్ని ఒకే చోట నిర్వహించుకోవడానికి రూపొందించిన హెల్త్‌కేర్ అప్లికేషన్.',
      questionHi: 'हीलोरा क्या है?',
      answerHi:
          'हीलोरा एक हेल्थकेयर एप्लिकेशन है जो मरीजों को स्वास्थ्य सेवाएं खोजने और अपनी स्वास्थ्य जानकारी एक जगह प्रबंधित करने में मदद करता है।',
    ),
    HelpFaqEntry(
      id: 'faq_reset_pw',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      question: 'How do I reset my password?',
      answer:
          'Select Forgot Password on the Login screen and follow the password recovery instructions sent to your registered email address.',
      actionLabel: 'Reset Password',
      actionRoute: '/forgot-password',
      questionTe: 'నా పాస్‌వర్డ్‌ను ఎలా రీసెట్ చేయాలి?',
      answerTe:
          'లాగిన్ స్క్రీన్‌లో "Forgot Password" ఎంచుకొని, మీ నమోదిత ఇమెయిల్‌కు పంపబడిన సూచనలను అనుసరించండి.',
      questionHi: 'मैं अपना पासवर्ड कैसे रीसेट करूं?',
      answerHi:
          'लॉगिन स्क्रीन पर "Forgot Password" चुनें और अपने पंजीकृत ईमेल पर भेजे गए पासवर्ड रिकवरी निर्देशों का पालन करें।',
    ),
    HelpFaqEntry(
      id: 'faq_update_profile',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      question: 'How do I update my profile?',
      answer:
          'Go to My Profile > Personal Details or tap Edit Profile from the profile header card to update your phone number, gender, date of birth, or photo.',
      actionLabel: 'Open Personal Details',
      actionRoute: '/profile/personal-details',
      questionTe: 'నా ప్రొఫైల్‌ను ఎలా అప్‌డేట్ చేయాలి?',
      answerTe:
          'మీ ఫోన్ నంబర్, జెండర్, పుట్టిన తేదీ లేదా ఫోటోను మార్చడానికి My Profile > Personal Details కి వెళ్లండి.',
      questionHi: 'मैं अपनी प्रोफ़ाइल कैसे अपडेट करूं?',
      answerHi:
          'अपना फोन नंबर, जेंडर, जन्म तिथि या फोटो अपडेट करने के लिए My Profile > Personal Details पर जाएं।',
    ),
    HelpFaqEntry(
      id: 'faq_download_data',
      topicId: 'privacy_security',
      topicLabel: 'Privacy & Security',
      question: 'How do I download my account information?',
      answer:
          'Open Privacy & Data Management to view the available data export options and request a downloadable archive.',
      relatedGuideId: 'guide_privacy_settings',
      actionLabel: 'Download My Data',
      actionRoute: '/profile/settings/privacy-data',
    ),
    HelpFaqEntry(
      id: 'faq_delete_account',
      topicId: 'privacy_security',
      topicLabel: 'Privacy & Security',
      question: 'How do I delete my account?',
      answer:
          'Open Settings, select Privacy & Data Management and choose Delete Account. Review the information affected by deletion, optionally download a copy of your data, and complete identity verification using your password or Google account. Once you confirm permanent deletion, account access is restricted immediately while server-side removal proceeds according to our retention policy.',
      actionLabel: 'Delete Account',
      actionRoute: '/profile/settings/delete-account',
    ),
    HelpFaqEntry(
      id: 'faq_create_account',
      topicId: 'getting_started',
      topicLabel: 'Getting Started',
      question: 'How do I create an account?',
      answer:
          'Tap Create Account on the Sign In screen, enter your full name, email address, and a strong password, then complete your profile and email verification.',
      relatedGuideId: 'guide_getting_started',
      questionTe: 'నేను కొత్త ఖాతాను ఎలా సృష్టించాలి?',
      answerTe:
          'సైన్ ఇన్ స్క్రీన్‌లో "Create Account" పై నొక్కి, మీ పేరు, ఇమెయిల్ మరియు బలమైన పాస్‌వర్డ్‌ను నమోదు చేయండి.',
      questionHi: 'मैं नया अकाउंट कैसे बनाऊं?',
      answerHi:
          'साइन इन स्क्रीन पर "Create Account" पर टैप करें, अपना पूरा नाम, ईमेल पता और पासवर्ड दर्ज करें।',
    ),
    HelpFaqEntry(
      id: 'faq_change_pw',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      question: 'How do I change my password?',
      answer:
          'Open Settings, select Account & Security, and choose Change Password.',
      relatedGuideId: 'guide_change_pw_security',
      actionLabel: 'Change Password',
      actionRoute: '/profile/settings/change-password',
      questionHi: 'मैं अपना पासवर्ड कैसे बदलूं?',
      answerHi:
          'Settings खोलें, Account & Security चुनें, और Change Password पर टैप करें।',
    ),
    HelpFaqEntry(
      id: 'faq_update_email',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      question: 'How do I update my email address?',
      answer:
          'Open Account & Security or Settings > Change Email Address, verify your identity, and confirm the 6-digit verification code sent to your new email.',
      actionLabel: 'Update Email Address',
      actionRoute: '/profile/settings/change-email',
    ),
    HelpFaqEntry(
      id: 'faq_emergency_contacts',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      question: 'How do I update my emergency contacts?',
      answer:
          'Go to My Profile and select Emergency Contact to add, edit, set a primary contact, or remove emergency contacts saved to your account.',
      actionLabel: 'Manage Emergency Contacts',
      actionRoute: '/profile/emergency-contact',
    ),
    HelpFaqEntry(
      id: 'faq_notif',
      topicId: 'getting_started',
      topicLabel: 'Getting Started',
      question: 'How do I change my notification preferences?',
      answer:
          'Open Settings > Notifications to toggle Appointment Reminders, Medication Reminders, delivery channels, and Quiet Hours.',
      relatedGuideId: 'guide_notif_prefs',
      actionLabel: 'Notification Preferences',
      actionRoute: '/profile/settings/notifications',
    ),
    HelpFaqEntry(
      id: 'faq_book_appt',
      topicId: 'getting_started',
      topicLabel: 'Getting Started',
      question: 'How do I book or reschedule an appointment?',
      answer:
          'Browse specialists in the Doctors tab, select a date and time slot, and confirm your visit. Upcoming bookings can be rescheduled or cancelled from the Appointments tab.',
      actionLabel: 'Browse Doctors',
      actionRoute: '/doctors',
    ),
    HelpFaqEntry(
      id: 'faq_privacy_policy',
      topicId: 'privacy_security',
      topicLabel: 'Privacy & Security',
      question: 'Where can I read the Privacy Policy?',
      answer:
          'The Privacy Policy is available from Settings and the Help Centre.',
      relatedGuideId: 'guide_privacy_settings',
      actionLabel: 'View Privacy Policy',
      actionRoute: '/privacy',
    ),
  ];

  static HelpGuideItem? guideById(String? id) {
    if (id == null) return null;
    for (final g in guides) {
      if (g.id == id) return g;
    }
    return null;
  }

  static const String articleFeedbackKey = 'healora_article_feedback_v1';

  static const List<HelpGuideItem> guides = [
    HelpGuideItem(
      id: 'guide_getting_started',
      topicId: 'getting_started',
      topicLabel: 'Getting Started',
      readTime: '3 min read',
      title: 'Getting started with Healora.',
      summary:
          'Create your profile, discover doctors and set up your first reminders.',
      body:
          '1. Complete your Personal Details & Health Profile so doctors can review allergies and blood group before visits.\n\n'
          '2. Use Search & Filters in the Doctors tab to book in-person or video consultations.\n\n'
          '3. Turn on Appointment and Medication Reminders in Settings > Notifications so you never miss a dose or consultation.',
      introParagraphs: [
        'Healora helps you organize upcoming doctor visits, health profiles, prescriptions, and reminders in one accessible workspace.',
      ],
      beforeYouBegin: [
        'Complete your Personal Details and emergency contact information.',
        'Add known allergies and medical conditions in Health Profile.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Complete your health profile',
          description:
              'Open My Profile > Health Card & Medical Info so your doctors can review key health notes prior to a consultation.',
        ),
        HelpArticleStep(
          title: 'Discover specialists and book a visit',
          description:
              'Use the Doctors tab to filter by specialty, availability, and consultation fee, then select an available time slot.',
        ),
        HelpArticleStep(
          title: 'Enable care reminders',
          description:
              'Turn on Appointment and Medication Reminders in Settings > Notifications to receive timely alerts before visits.',
        ),
      ],
      callouts: [
        HelpArticleCallout(
          tone: HelpCalloutTone.info,
          title: 'Good to know',
          body:
              'You can switch between in-person clinic visits and video consultations anytime while booking.',
        ),
      ],
      primaryActionLabel: 'Browse Doctors',
      primaryActionRoute: '/doctors',
      secondaryActionLabel: 'Notification Preferences',
      secondaryActionRoute: '/profile/settings/notifications',
      relatedFaqIds: [
        'faq_what_is_healora',
        'faq_create_account',
        'faq_book_appt',
      ],
      relatedGuideIds: ['guide_notif_prefs', 'guide_account_security'],
    ),
    HelpGuideItem(
      id: 'guide_reset_password',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      readTime: '3 min read',
      title: 'How to reset your password',
      summary:
          'Follow these simple steps to recover access to your Healora account securely.',
      body:
          'Open Healora, select Forgot Password on the Login screen, enter your registered email address, check your inbox, and create a strong new password.',
      introParagraphs: [
        "If you've forgotten your Healora password, you can recover access to your account using the email address associated with your account. This guide explains how to request a password reset, create a new password and sign in again.",
        'If you originally created your account using Google Sign-In, password recovery is managed through your Google Account.',
      ],
      beforeYouBegin: [
        'Make sure you have access to your registered email address.',
        'Check that your internet connection is working.',
        'Confirm which sign-in method you use.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Open the Login screen',
          description: 'Open Healora and navigate to the Login screen.',
        ),
        HelpArticleStep(
          title: 'Select Forgot Password',
          description: 'Tap Forgot Password below the password field.',
          previewKind: 'login_forgot_password',
          previewCaption:
              'Tap Forgot Password below the password field on the Login screen.',
        ),
        HelpArticleStep(
          title: 'Enter your email address',
          description:
              'Enter the email address associated with your Healora account (for example, alex@example.com) and submit the recovery request.',
        ),
        HelpArticleStep(
          title: 'Check your email',
          description:
              'Open your email inbox and follow the password recovery instructions. If the message does not arrive, check your spam folder and use the resend option when available.',
        ),
        HelpArticleStep(
          title: 'Create a new password',
          description:
              "Enter a new password that meets Healora's current password requirements and confirm it.",
        ),
        HelpArticleStep(
          title: 'Sign in again',
          description:
              'After successfully resetting your password, return to the Login screen and sign in using your new credentials.',
        ),
      ],
      callouts: [
        HelpArticleCallout(
          tone: HelpCalloutTone.info,
          title: 'Good to know',
          body:
              'If you originally signed in using Google, you may need to manage your password through your Google Account instead of Healora.',
        ),
        HelpArticleCallout(
          tone: HelpCalloutTone.security,
          title: 'Keep your account secure',
          body:
              'Use a strong, unique password and never share your password or verification codes with anyone.',
        ),
        HelpArticleCallout(
          tone: HelpCalloutTone.important,
          title: 'Important',
          body:
              'Only use password recovery instructions that you requested through Healora. Do not share recovery links or verification codes with other people.',
        ),
      ],
      troubleshooting: [
        HelpArticleTroubleItem(
          question: "I didn't receive the recovery email.",
          answer:
              'Check your spam folder, confirm that the entered email address is correct and use the resend option when available.',
        ),
        HelpArticleTroubleItem(
          question: "My recovery link isn't working.",
          answer:
              'Recovery links expire after a short period for your security. Return to Forgot Password and request a fresh recovery link.',
        ),
        HelpArticleTroubleItem(
          question: 'I signed in using Google.',
          answer:
              'If your account uses Google Sign-In, tap Continue with Google on the Login screen or manage your credentials in your Google Account settings.',
        ),
        HelpArticleTroubleItem(
          question: 'I no longer have access to my registered email.',
          answer:
              'Contact Healora Support with your account details so our team can help verify your identity and update your sign-in options.',
        ),
      ],
      primaryActionLabel: 'Open Password Recovery',
      primaryActionRoute: '/forgot-password',
      secondaryActionLabel: 'Account & Security',
      secondaryActionRoute: '/profile/settings/account-security',
      relatedFaqIds: [
        'faq_change_pw',
        'faq_update_email',
        'faq_reset_pw',
      ],
      relatedGuideIds: [
        'guide_account_security',
        'guide_change_email',
        'guide_privacy_settings',
      ],
    ),
    HelpGuideItem(
      id: 'guide_account_security',
      topicId: 'privacy_security',
      topicLabel: 'Privacy & Security',
      readTime: '4 min read',
      title: 'Keeping your account secure.',
      summary:
          'Manage passwords, review sign-in sessions and protect your data.',
      body:
          '1. Use a unique 12+ character passphrase in Settings > Account & Security > Change Password.\n\n'
          '2. Enable Biometric App Lock under Account Protection to require device authentication when opening Healora.\n\n'
          '3. Review active sessions regularly and use "Sign Out Other Sessions" if you ever signed in on a shared device.',
      introParagraphs: [
        'Your Healora account holds personal details and health records. A few simple security settings keep your information protected across devices.',
      ],
      beforeYouBegin: [
        'Ensure your registered email address is verified.',
        'Check that your device screen lock or biometrics are configured.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Use a strong passphrase',
          description:
              'Create a 12+ character password with uppercase, lowercase, numbers, and symbols in Settings > Account & Security > Change Password.',
        ),
        HelpArticleStep(
          title: 'Enable Biometric App Lock',
          description:
              'Turn on App Lock under Account Protection so Healora requires fingerprint or device unlock after inactivity.',
        ),
        HelpArticleStep(
          title: 'Review active sessions',
          description:
              'Inspect recent sessions in Account & Security and sign out unrecognized or shared devices immediately.',
        ),
      ],
      callouts: [
        HelpArticleCallout(
          tone: HelpCalloutTone.security,
          title: 'Keep your account secure',
          body:
              'Healora support will never ask you for your password or one-time verification code.',
        ),
      ],
      primaryActionLabel: 'Account & Security',
      primaryActionRoute: '/profile/settings/account-security',
      secondaryActionLabel: 'Change Password',
      secondaryActionRoute: '/profile/settings/change-password',
      relatedFaqIds: ['faq_change_pw', 'faq_reset_pw', 'faq_privacy_policy'],
      relatedGuideIds: ['guide_reset_password', 'guide_privacy_settings'],
    ),
    HelpGuideItem(
      id: 'guide_change_pw_security',
      topicId: 'privacy_security',
      topicLabel: 'Privacy & Security',
      readTime: '3 min read',
      title: 'Change password and security settings.',
      summary:
          'Update your current password or review active sign-in sessions.',
      body:
          'Open Settings > Account & Security to inspect your registered sign-in methods, change your email or password, configure Auto-Lock timing, and sign out other devices.',
      introParagraphs: [
        'When you already know your current password, you can rotate it anytime directly inside Account & Security.',
      ],
      beforeYouBegin: [
        'Have your current Healora password ready.',
        'Choose a unique password you do not reuse on other websites.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Open Account & Security',
          description: 'Go to Settings and tap Account & Security.',
        ),
        HelpArticleStep(
          title: 'Select Change Password',
          description:
              'Enter your current password once, then enter and confirm your new password.',
        ),
        HelpArticleStep(
          title: 'Review other signed-in devices',
          description:
              'Optionally sign out other active sessions once your password is updated.',
        ),
      ],
      primaryActionLabel: 'Change Password',
      primaryActionRoute: '/profile/settings/change-password',
      secondaryActionLabel: 'Account & Security',
      secondaryActionRoute: '/profile/settings/account-security',
      relatedFaqIds: ['faq_change_pw', 'faq_reset_pw'],
      relatedGuideIds: ['guide_reset_password', 'guide_account_security'],
    ),
    HelpGuideItem(
      id: 'guide_change_email',
      topicId: 'account_profile',
      topicLabel: 'Account & Profile',
      readTime: '3 min read',
      title: 'Changing your email address',
      summary: 'Verify identity and confirm a new email.',
      body:
          'Open Settings > Account & Security > Change Email Address, verify your identity, and enter the 6-digit code sent to your new email.',
      introParagraphs: [
        'Keeping your primary email address up to date ensures you continue receiving appointment alerts, password recovery links, and security notices.',
      ],
      beforeYouBegin: [
        'Verify you can access both your current account and your new email inbox.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Open Change Email Address',
          description:
              'Navigate to Settings > Account & Security and select Change Email Address.',
        ),
        HelpArticleStep(
          title: 'Enter your new email',
          description:
              'Type your new email address and confirm your identity with your password.',
        ),
        HelpArticleStep(
          title: 'Confirm the 6-digit code',
          description:
              'Enter the verification code sent to your new email inbox to complete the switch.',
        ),
      ],
      primaryActionLabel: 'Change Email Address',
      primaryActionRoute: '/profile/settings/change-email',
      secondaryActionLabel: 'Account & Security',
      secondaryActionRoute: '/profile/settings/account-security',
      relatedFaqIds: ['faq_update_email', 'faq_update_profile'],
      relatedGuideIds: ['guide_reset_password', 'guide_account_security'],
    ),
    HelpGuideItem(
      id: 'guide_notif_prefs',
      topicId: 'getting_started',
      topicLabel: 'Preferences',
      readTime: '2 min read',
      title: 'Managing your notification preferences.',
      summary: 'Choose when and how Healora reminds you about care.',
      body:
          'Customize reminder intervals for Appointments (up to 3 intervals) and Video Consultations (up to 2 intervals), configure Quiet Hours with Do Not Disturb, and choose In-App, Push, or Email channels.',
      introParagraphs: [
        'Tailor Healora reminders to fit your daily routine—control timing intervals, delivery channels, and overnight Quiet Hours.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Open Notification Settings',
          description: 'Tap Settings > Notifications from your Profile tab.',
        ),
        HelpArticleStep(
          title: 'Pick reminder timing',
          description:
              'Select up to 3 reminder intervals before appointments and customize medication schedules.',
        ),
        HelpArticleStep(
          title: 'Configure Quiet Hours',
          description:
              'Set start and end times so non-urgent reminders stay silent while you rest.',
        ),
      ],
      primaryActionLabel: 'Notification Preferences',
      primaryActionRoute: '/profile/settings/notifications',
      secondaryActionLabel: 'Settings',
      secondaryActionRoute: '/profile/settings',
      relatedFaqIds: ['faq_notif', 'faq_book_appt'],
      relatedGuideIds: ['guide_getting_started', 'guide_privacy_settings'],
    ),
    HelpGuideItem(
      id: 'guide_privacy_settings',
      topicId: 'privacy_security',
      topicLabel: 'Privacy & Security',
      readTime: '5 min read',
      title: 'Understanding your privacy settings.',
      summary:
          'Control analytics, permissions and exports.',
      body:
          'In Settings > Privacy & Data, optional usage analytics, personalization, and diagnostic reports are off by default. You can inspect device permissions, clear local temporary files, or export a full archive of your Healora records at any time.',
      introParagraphs: [
        'Your health information belongs to you. Healora separates essential account functionality from optional analytics and gives you direct export controls.',
      ],
      beforeYouBegin: [
        'Review which data categories you want to include before starting an export.',
      ],
      steps: [
        HelpArticleStep(
          title: 'Review optional privacy toggles',
          description:
              'Open Settings > Privacy & Data to adjust Usage Analytics, Experience Personalization, and Crash Reports.',
        ),
        HelpArticleStep(
          title: 'Inspect device permissions',
          description:
              'Check Camera, Microphone, Notifications, and Storage permissions used for video calls and medical uploads.',
        ),
        HelpArticleStep(
          title: 'Download or export your archive',
          description:
              'Use Download My Data to export your profile, appointments, and records in JSON, CSV, or PDF format.',
        ),
      ],
      callouts: [
        HelpArticleCallout(
          tone: HelpCalloutTone.info,
          title: 'Good to know',
          body:
              'Disabling optional analytics never affects your ability to book appointments or access records.',
        ),
      ],
      primaryActionLabel: 'Privacy & Data',
      primaryActionRoute: '/profile/settings/privacy-data',
      secondaryActionLabel: 'View Privacy Policy',
      secondaryActionRoute: '/privacy',
      relatedFaqIds: [
        'faq_download_data',
        'faq_privacy_policy',
        'faq_delete_account',
      ],
      relatedGuideIds: ['guide_account_security', 'guide_reset_password'],
    ),
  ];

  static HelpFaqEntry? faqById(String id) {
    for (final f in popularFaqs) {
      if (f.id == id) return f;
    }
    return null;
  }
}

List<RecentSupportRequest> defaultDemoSupportTickets() {
  final now = DateTime.now();
  return [
    RecentSupportRequest(
      id: 'HLR-2026-000124',
      subject: 'Unable to update my profile picture',
      status: 'Awaiting You',
      updatedAt: 'Today, 2:30 PM',
      category: 'Account & Profile',
      issueType: 'Profile picture issue',
      message:
          'When I select a new photo from my gallery, the upload indicator spins and then returns an unexpected error.',
      lastSnippet: 'Could you provide a screenshot of the error?',
      unreadReplies: 1,
      attachmentCount: 1,
      updatedEpochMs: now.subtract(const Duration(hours: 2)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(hours: 5)).millisecondsSinceEpoch,
    ),
    RecentSupportRequest(
      id: 'HLR-2026-000118',
      subject: 'Application crashes on startup',
      status: 'In Progress',
      updatedAt: 'Today, 11:20 AM',
      category: 'Technical Issues',
      issueType: 'Application crashes',
      message:
          'The app closes unexpectedly right after opening the dashboard.',
      lastSnippet: "We're reviewing the issue you reported.",
      unreadReplies: 2,
      attachmentCount: 2,
      updatedEpochMs: now.subtract(const Duration(hours: 6)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(days: 1)).millisecondsSinceEpoch,
    ),
    RecentSupportRequest(
      id: 'HLR-2026-000112',
      subject: 'Unable to receive verification email',
      status: 'Open',
      updatedAt: 'Yesterday, 4:15 PM',
      category: 'Login & Authentication',
      issueType: 'Email verification issue',
      message: 'Verification email is not arriving after multiple attempts.',
      lastSnippet: 'Your request has been submitted.',
      updatedEpochMs: now.subtract(const Duration(days: 1, hours: 4)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(days: 1, hours: 4)).millisecondsSinceEpoch,
    ),
    RecentSupportRequest(
      id: 'HLR-2026-000094',
      subject: 'Unable to change account password',
      status: 'Resolved',
      updatedAt: '10 Dec 2026',
      category: 'Login & Authentication',
      message: 'Needed assistance resetting password with Google sign-in.',
      lastSnippet: 'Password recovery instructions were provided.',
      updatedEpochMs: now.subtract(const Duration(days: 4)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(days: 6)).millisecondsSinceEpoch,
    ),
    RecentSupportRequest(
      id: 'HLR-2026-000074',
      subject: 'Lab report PDF fails to open',
      status: 'Resolved',
      updatedAt: '4 Dec 2026',
      category: 'Technical Issues',
      issueType: 'Document viewer',
      message: 'Downloaded report failed to preview in viewer.',
      lastSnippet: 'Updated viewer instructions sent.',
      updatedEpochMs: now.subtract(const Duration(days: 10)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(days: 12)).millisecondsSinceEpoch,
    ),
    RecentSupportRequest(
      id: 'HLR-2026-000068',
      subject: 'Two-factor authentication setup help',
      status: 'Resolved',
      updatedAt: '1 Dec 2026',
      category: 'Privacy & Security',
      issueType: 'Security setup',
      message: 'Needed guidance setting up biometric app lock.',
      lastSnippet: 'Authenticator pairing verified.',
      updatedEpochMs: now.subtract(const Duration(days: 13)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(days: 15)).millisecondsSinceEpoch,
    ),
    RecentSupportRequest(
      id: 'HLR-2026-000082',
      subject: 'How to update personal information',
      status: 'Closed',
      updatedAt: '8 Dec 2026',
      category: 'Account & Profile',
      message: 'Question about editing personal details and phone number.',
      updatedEpochMs: now.subtract(const Duration(days: 6)).millisecondsSinceEpoch,
      createdEpochMs: now.subtract(const Duration(days: 8)).millisecondsSinceEpoch,
    ),
  ];
}

Future<List<RecentSupportRequest>> loadRecentSupportTickets() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(HelpCentreCatalog.recentTicketsKey);
  if (raw == null || raw.isEmpty) {
    return defaultDemoSupportTickets();
  }
  try {
    final decoded = jsonDecode(raw);
    if (decoded is List) {
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(RecentSupportRequest.fromJson)
          .toList();
    }
  } catch (_) {}
  return const [];
}

Future<void> saveAllSupportTicketsLocally(
  List<RecentSupportRequest> tickets,
) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(
    HelpCentreCatalog.recentTicketsKey,
    jsonEncode(tickets.map((e) => e.toJson()).toList()),
  );
  final activeCount = tickets.where((t) => t.isActive).length;
  await prefs.setInt(HelpCentreCatalog.openTicketsCountKey, activeCount);
}

Future<void> recordSupportTicketLocally(RecentSupportRequest ticket) async {
  final existing = await loadRecentSupportTickets();
  final nowMs = DateTime.now().millisecondsSinceEpoch;
  final normalized = ticket.updatedEpochMs == 0
      ? ticket.copyWith(updatedEpochMs: nowMs)
      : ticket;
  final updated = [
    normalized,
    ...existing.where((t) => t.id != normalized.id),
  ];
  await saveAllSupportTicketsLocally(updated);
}

Future<Map<String, bool>> loadFaqFeedbackMap() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(HelpCentreCatalog.faqFeedbackKey);
  if (raw == null || raw.isEmpty) return const {};
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic>) {
      return decoded.map((k, v) => MapEntry(k, v == true));
    }
  } catch (_) {}
  return const {};
}

Future<void> saveArticleFeedbackLocally({
  required String articleId,
  required bool helpful,
  List<String> reasons = const [],
  String comment = '',
}) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(HelpCentreCatalog.articleFeedbackKey);
  Map<String, dynamic> map = {};
  if (raw != null && raw.isNotEmpty) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        map = Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
  }
  map[articleId] = {
    'helpful': helpful,
    'reasons': reasons,
    'comment': comment,
    'updatedAt': DateTime.now().toIso8601String(),
  };
  await prefs.setString(
    HelpCentreCatalog.articleFeedbackKey,
    jsonEncode(map),
  );
}

Future<Map<String, dynamic>?> loadArticleFeedbackLocally(
  String articleId,
) async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(HelpCentreCatalog.articleFeedbackKey);
  if (raw == null || raw.isEmpty) return null;
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map<String, dynamic> && decoded[articleId] is Map) {
      return Map<String, dynamic>.from(decoded[articleId] as Map);
    }
  } catch (_) {}
  return null;
}

Future<void> saveFaqFeedbackLocally(String faqId, bool helpful) async {
  final existing = Map<String, bool>.from(await loadFaqFeedbackMap());
  existing[faqId] = helpful;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(HelpCentreCatalog.faqFeedbackKey, jsonEncode(existing));
}
