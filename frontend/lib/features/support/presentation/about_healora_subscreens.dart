import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';

class OpenSourcePackageSpec {
  const OpenSourcePackageSpec({
    required this.name,
    required this.licenseName,
    required this.licenseText,
  });

  final String name;
  final String licenseName;
  final String licenseText;
}

class AboutHealoraCatalog {
  AboutHealoraCatalog._();

  static const String portfolioUrl = 'https://bhanushankar.dev';
  static const String shareUrl = 'https://healora-dev.netlify.app';

  static const List<String> techStack = [
    'Flutter',
    'Dart',
    'Python',
    'FastAPI',
    'PostgreSQL',
    'Supabase',
    'Riverpod',
  ];

  static const List<OpenSourcePackageSpec> packages = [
    OpenSourcePackageSpec(
      name: 'flutter_riverpod',
      licenseName: 'MIT License',
      licenseText:
          'Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files, to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software.',
    ),
    OpenSourcePackageSpec(
      name: 'go_router',
      licenseName: 'BSD-3-Clause License',
      licenseText:
          'Redistribution and use in source and binary forms, with or without modification, are permitted provided that the following conditions are met: 1. Redistributions of source code must retain the above copyright notice. 2. Redistributions in binary form must reproduce the above copyright notice.',
    ),
    OpenSourcePackageSpec(
      name: 'google_fonts',
      licenseName: 'Apache-2.0 License',
      licenseText:
          'Licensed under the Apache License, Version 2.0. You may obtain a copy of the License at http://www.apache.org/licenses/LICENSE-2.0. Unless required by applicable law or agreed to in writing, software distributed under the License is distributed on an "AS IS" BASIS.',
    ),
    OpenSourcePackageSpec(
      name: 'dio',
      licenseName: 'MIT License',
      licenseText:
          'Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files, to deal in the Software without restriction.',
    ),
    OpenSourcePackageSpec(
      name: 'fl_chart',
      licenseName: 'MIT License',
      licenseText:
          'Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files to deal in the Software without restriction.',
    ),
    OpenSourcePackageSpec(
      name: 'intl',
      licenseName: 'BSD-3-Clause License',
      licenseText:
          'Redistribution and use in source and binary forms, with or without modification, are permitted provided that the copyright notice and disclaimer are retained.',
    ),
    OpenSourcePackageSpec(
      name: 'lucide_icons_flutter',
      licenseName: 'ISC License',
      licenseText:
          'Permission to use, copy, modify, and/or distribute this software for any purpose with or without fee is hereby granted, provided that the above copyright notice appears in all copies.',
    ),
    OpenSourcePackageSpec(
      name: 'shared_preferences',
      licenseName: 'BSD-3-Clause License',
      licenseText:
          'Redistribution and use in source and binary forms, with or without modification, are permitted provided that the copyright notice and conditions are satisfied.',
    ),
  ];
}

class AboutStrings {
  const AboutStrings({
    required this.appBarTitle,
    required this.tagline,
    required this.aboutHeadline,
    required this.aboutBody,
    required this.missionEyebrow,
    required this.missionTitle,
    required this.missionBody,
    required this.visionEyebrow,
    required this.visionTitle,
    required this.visionBody,
    required this.everythingTitle,
  });

  final String appBarTitle;
  final String tagline;
  final String aboutHeadline;
  final String aboutBody;
  final String missionEyebrow;
  final String missionTitle;
  final String missionBody;
  final String visionEyebrow;
  final String visionTitle;
  final String visionBody;
  final String everythingTitle;

  static AboutStrings forLanguage(String lang) {
    if (lang == 'Telugu') {
      return const AboutStrings(
        appBarTitle: 'హీలోరా గురించి',
        tagline: 'ఆరోగ్య సంరక్షణ, మీకు మరింత చేరువలో.',
        aboutHeadline: 'ఆరోగ్య సంరక్షణ మరింత సులభతరం.',
        aboutBody:
            'హీలోరా రోజువారీ ఆరోగ్య సంరక్షణ అవసరాలను ఒకే సులభమైన యాప్‌లో అందిస్తుంది. వైద్యులను కనుగొనడం నుండి అపాయింట్‌మెంట్‌లు మరియు రికార్డుల నిర్వహణ వరకు అన్నీ సులభంగా పొందండి.',
        missionEyebrow: 'మా లక్ష్యం',
        missionTitle: 'ఆరోగ్య సంరక్షణను సులభతరం చేయడం.',
        missionBody:
            'ఆలోచనాత్మక డిజైన్ మరియు విశ్వసనీయ సాంకేతికత ద్వారా రోగి-కేంద్రీకృత ఆరోగ్య నిర్వహణను అందించడం.',
        visionEyebrow: 'మా దృష్టి',
        visionTitle: 'మరింత అనుసంధానిత ఆరోగ్య అనుభవం.',
        visionBody:
            'ప్రతి ఒక్కరూ తమ ఆరోగ్య సమాచారాన్ని ఆత్మవిశ్వాసంతో ఒకే డిజిటల్ అనుభవంలో నిర్వహించుకునే భవిష్యత్తు.',
        everythingTitle: 'మీకు కావలసినవన్నీ, ఒకే చోట.',
      );
    }
    if (lang == 'Hindi') {
      return const AboutStrings(
        appBarTitle: 'हीलोरा के बारे में',
        tagline: 'स्वास्थ्य सेवा, आपके और करीब।',
        aboutHeadline: 'स्वास्थ्य सेवा को सरल बनाया।',
        aboutBody:
            'हीलोरा आवश्यक स्वास्थ्य सेवाओं को एक सहज ऐप में लाता है—डॉक्टरों की खोज से लेकर अपॉइंटमेंट और मेडिकल रिकॉर्ड प्रबंधन तक सब कुछ आसान बनता है।',
        missionEyebrow: 'हमारा मिशन',
        missionTitle: 'स्वास्थ्य सेवा को आसान बनाना।',
        missionBody:
            'सोच-समझकर बनाए गए डिज़ाइन और भरोसेमंद तकनीक से रोगी-प्रथम स्वास्थ्य अनुभव प्रदान करना।',
        visionEyebrow: 'हमारा विज़न',
        visionTitle: 'एक अधिक जुड़ा हुआ स्वास्थ्य अनुभव।',
        visionBody:
            'एक ऐसा भविष्य जहाँ व्यक्ति एक ही डिजिटल अनुभव के माध्यम से अपनी स्वास्थ्य जानकारी आसानी से व्यवस्थित कर सकें।',
        everythingTitle: 'आपको जो चाहिए, सब एक साथ।',
      );
    }
    return const AboutStrings(
      appBarTitle: 'About Healora',
      tagline: 'Healthcare, closer to you.',
      aboutHeadline: 'Healthcare made simpler.',
      aboutBody:
          'Healora brings essential healthcare experiences together in one intuitive application. From discovering doctors and managing appointments to organizing health information, Healora is designed to make everyday healthcare management simpler and more accessible.',
      missionEyebrow: 'OUR MISSION',
      missionTitle: 'Making healthcare easier to navigate.',
      missionBody:
          'Our mission is to simplify healthcare management through thoughtful design, reliable technology and a patient-first experience.',
      visionEyebrow: 'OUR VISION',
      visionTitle: 'A more connected healthcare experience.',
      visionBody:
          'We envision a future where individuals can confidently organize their health information, access healthcare resources and manage their everyday health needs through a single digital experience.',
      everythingTitle: 'Everything you need, together.',
    );
  }
}

/// Release Notes / What's New screen opened from About Healora.
class WhatsNewScreen extends StatelessWidget {
  const WhatsNewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    const highlights = [
      'Introduced onboarding and account management.',
      'Added the home dashboard and navigation.',
      'Introduced profile and health profile management.',
      'Added application preferences and support experiences.',
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _SimpleTopBar(
              title: "What's New",
              surfaceColor: surfaceColor,
              borderColor: borderColor,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFDFF7F2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Version 1.0.0',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'Portfolio Preview',
                              style: TextStyle(fontSize: 11.5, color: subtleText),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Version 1.0.0 — Portfolio Preview',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final item in highlights)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 7),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '• ',
                                  style: TextStyle(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: subtleText,
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Searchable list of open-source packages used in Healora.
class OpenSourceLicensesScreen extends StatefulWidget {
  const OpenSourceLicensesScreen({super.key});

  @override
  State<OpenSourceLicensesScreen> createState() =>
      _OpenSourceLicensesScreenState();
}

class _OpenSourceLicensesScreenState extends State<OpenSourceLicensesScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    final q = _searchCtrl.text.trim().toLowerCase();
    final visible = AboutHealoraCatalog.packages
        .where((p) =>
            q.isEmpty ||
            p.name.toLowerCase().contains(q) ||
            p.licenseName.toLowerCase().contains(q))
        .toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _SimpleTopBar(
              title: 'Open Source Licenses',
              surfaceColor: surfaceColor,
              borderColor: borderColor,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                children: [
                  Text(
                    'Healora uses open-source software and libraries. We acknowledge the developers and communities behind these technologies.',
                    style:
                        TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.search, size: 17, color: subtleText),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: (_) => setState(() {}),
                            style: const TextStyle(fontSize: 13.5),
                            decoration: InputDecoration(
                              hintText: 'Search packages...',
                              hintStyle:
                                  TextStyle(fontSize: 13, color: subtleText),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              constraints: const BoxConstraints(),
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final pkg in visible) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => LicenseDetailScreen(package: pkg),
                        ),
                      ),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 32,
                              height: 32,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3330)
                                    : const Color(0xFFE6F7F4),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                LucideIcons.code,
                                size: 16,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    pkg.name,
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    pkg.licenseName,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: subtleText,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LicenseDetailScreen extends StatelessWidget {
  const LicenseDetailScreen({
    super.key,
    required this.package,
  });

  final OpenSourcePackageSpec package;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _SimpleTopBar(
              title: 'License Details',
              surfaceColor: surfaceColor,
              borderColor: borderColor,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                package.name,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFDFF7F2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                package.licenseName,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          package.licenseText,
                          style: TextStyle(
                            fontSize: 13,
                            color: subtleText,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class MedicalDisclaimerScreen extends StatelessWidget {
  const MedicalDisclaimerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _SimpleTopBar(
              title: 'Medical Disclaimer',
              surfaceColor: surfaceColor,
              borderColor: borderColor,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3330)
                                  : const Color(0xFFE6F7F4),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              LucideIcons.shield,
                              size: 17,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Medical Disclaimer',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Healora is an independent healthcare application portfolio demonstration. The application is designed to demonstrate healthcare management workflows and does not provide professional medical advice, diagnosis or treatment.\n\n'
                            'Doctor profiles, healthcare facilities, appointments, payments and consultations displayed in the demo may contain fictional or simulated information.\n\n'
                            'Healora is not an emergency response service. For medical concerns, consult a qualified healthcare professional. In a medical emergency, contact the appropriate local emergency service.',
                            style: TextStyle(
                              fontSize: 13,
                              color: subtleText,
                              height: 1.48,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Done'),
                    ),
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

Future<void> showShareHealoraSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  await showModalBottomSheet<void>(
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
            const SizedBox(height: 14),
            const Text(
              'Share Healora',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color:
                    isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'healora. — Healthcare, closer to you.',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AboutHealoraCatalog.shareUrl,
                          style: TextStyle(fontSize: 12, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () async {
                      await Clipboard.setData(
                        const ClipboardData(
                          text:
                              'healora. — Healthcare, closer to you.\n${AboutHealoraCatalog.shareUrl}',
                        ),
                      );
                      if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Healora share link copied.'),
                          ),
                        );
                      }
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD5F5EE),
                      foregroundColor: primaryColor,
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text(
                      'Copy',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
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

class _SimpleTopBar extends StatelessWidget {
  const _SimpleTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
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
                onTap: () => Navigator.of(context).maybePop(),
                child: const SizedBox(
                  width: 40,
                  height: 40,
                  child: Icon(Icons.arrow_back, size: 20),
                ),
              ),
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}
