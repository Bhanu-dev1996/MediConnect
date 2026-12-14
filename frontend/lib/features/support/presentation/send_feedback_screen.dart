import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/support/presentation/send_feedback_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full Send Feedback screen matching the Healora Figma specification with
/// 5-emoji experience rating, 2x3 feedback type cards, module selector,
/// screenshot picker & lightbox, diagnostic toggle, and tablet layout.
class SendFeedbackScreen extends ConsumerStatefulWidget {
  const SendFeedbackScreen({
    super.key,
    this.isOffline = false,
  });

  final bool isOffline;

  @override
  ConsumerState<SendFeedbackScreen> createState() => _SendFeedbackScreenState();
}

class _SendFeedbackScreenState extends ConsumerState<SendFeedbackScreen> {
  static const String _langPrefKey = 'healora_app_language';

  final TextEditingController _otherModuleCtrl = TextEditingController();
  final TextEditingController _subjectCtrl = TextEditingController();
  final TextEditingController _detailsCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String _language = 'English';
  int? _experienceIndex; // 0..4
  String? _selectedTypeId;
  String? _selectedModule;
  bool _includeTechnicalInfo = false;
  bool _allowFollowUpContact = false;
  bool _submittedOnce = false;
  bool _isSubmitting = false;
  String? _submitError;
  String? _submittedRefId;
  bool _allowPopOnce = false;

  final List<FeedbackScreenshotItem> _screenshots = [];

  @override
  void initState() {
    super.initState();
    _subjectCtrl.addListener(_onChanged);
    _detailsCtrl.addListener(_onChanged);
    _loadLanguage();
  }

  @override
  void dispose() {
    _subjectCtrl.removeListener(_onChanged);
    _detailsCtrl.removeListener(_onChanged);
    _otherModuleCtrl.dispose();
    _subjectCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _language = prefs.getString(_langPrefKey) ?? 'English';
    });
  }

  bool get _hasUnsavedChanges {
    if (_submittedRefId != null) return false;
    return _experienceIndex != null ||
        _selectedTypeId != null ||
        _selectedModule != null ||
        _subjectCtrl.text.trim().isNotEmpty ||
        _detailsCtrl.text.trim().isNotEmpty ||
        _screenshots.isNotEmpty;
  }

  String? get _typeError {
    if (!_submittedOnce) return null;
    return _selectedTypeId == null ? 'Please select a feedback type' : null;
  }

  String? get _detailsError {
    if (!_submittedOnce) return null;
    if (_detailsCtrl.text.trim().length < SendFeedbackCatalog.minDetailsLength) {
      return 'Please provide at least ${SendFeedbackCatalog.minDetailsLength} characters.';
    }
    return null;
  }

  bool get _isFormReady {
    return _selectedTypeId != null &&
        _detailsCtrl.text.trim().length >=
            SendFeedbackCatalog.minDetailsLength &&
        _screenshots.every((s) => !s.hasError) &&
        !widget.isOffline;
  }

  Future<void> _handleBackOrCancel() async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    final discard = await showDiscardFeedbackSheet(context);
    if (discard && mounted) {
      setState(() => _allowPopOnce = true);
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _pickModule() async {
    final mod = await showFeedbackModuleSheet(
      context,
      selected: _selectedModule,
    );
    if (mod != null && mounted) {
      setState(() => _selectedModule = mod);
    }
  }

  Future<void> _addScreenshot() async {
    if (_screenshots.length >= SendFeedbackCatalog.maxScreenshots) return;
    final src = await showAddFeedbackScreenshotSheet(context);
    if (src == null || !mounted) return;

    if (src == FeedbackScreenshotSource.demoSample) {
      setState(() {
        _screenshots.add(
          FeedbackScreenshotItem(
            name: 'home-screen-${_screenshots.length + 1}.png',
            sizeLabel: '1.2 MB',
            bytes: null,
          ),
        );
      });
      return;
    }

    try {
      final XFile? file = await _picker.pickImage(
        source: src == FeedbackScreenshotSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final name = file.name.isEmpty ? 'screenshot.png' : file.name;
      final dot = name.lastIndexOf('.');
      final ext = (dot >= 0 ? name.substring(dot + 1) : 'PNG').toUpperCase();

      String? err;
      if (ext != 'JPG' && ext != 'JPEG' && ext != 'PNG') {
        err =
            "$name is not a supported image format. Please choose JPG, JPEG or PNG.";
      } else if (bytes.length > SendFeedbackCatalog.maxBytes) {
        err = '$name exceeds the 5 MB limit.';
      }

      final mb = (bytes.length / (1024 * 1024));
      final sizeLabel = mb >= 1
          ? '${mb.toStringAsFixed(1)} MB'
          : '${(bytes.length / 1024).clamp(1, 1023).round()} KB';

      setState(() {
        _screenshots.add(
          FeedbackScreenshotItem(
            name: name,
            sizeLabel: sizeLabel,
            bytes: err == null ? bytes : null,
            errorMessage: err,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _screenshots.add(
          const FeedbackScreenshotItem(
            name: 'screen-capture.png',
            sizeLabel: '0 KB',
            bytes: null,
            errorMessage: "Couldn't read image file. Please try again.",
          ),
        );
      });
    }
  }

  Future<void> _submitFeedback() async {
    setState(() {
      _submittedOnce = true;
      _submitError = null;
    });
    if (!_isFormReady) return;

    setState(() => _isSubmitting = true);
    try {
      final selectedType = SendFeedbackCatalog.feedbackTypes.firstWhere(
        (t) => t.id == _selectedTypeId,
        orElse: () => SendFeedbackCatalog.feedbackTypes.first,
      );
      final modName = _selectedModule == 'Other' &&
              _otherModuleCtrl.text.trim().isNotEmpty
          ? _otherModuleCtrl.text.trim()
          : (_selectedModule ?? 'General Application');
      final mood = _experienceIndex == null
          ? 'Not rated'
          : const [
              'Very Poor',
              'Poor',
              'Average',
              'Good',
              'Excellent',
            ][_experienceIndex!];

      final body = StringBuffer()
        ..writeln('Type: ${selectedType.title}')
        ..writeln('Experience: $mood')
        ..writeln('Module: $modName')
        ..writeln('Details: ${_detailsCtrl.text.trim()}');
      if (_allowFollowUpContact) {
        body.writeln('Follow-up contact permitted: Yes');
      }
      if (_includeTechnicalInfo) {
        body.writeln(
          'Tech Info: App v1.0.0 (104), OS ${_osLabel()}, Locale ${_localeTag()}',
        );
      }

      final subject = _subjectCtrl.text.trim().isNotEmpty
          ? _subjectCtrl.text.trim()
          : '${selectedType.title} - $modName';

      String refId;
      if (!kUseMockData) {
        refId = await ref.read(phase3ApiServiceProvider).submitAppFeedback(
              experienceRating:
                  _experienceIndex == null ? null : _experienceIndex! + 1,
              feedbackType: selectedType.title,
              moduleName: modName,
              subject: subject,
              details: _detailsCtrl.text.trim(),
              allowFollowUp: _allowFollowUpContact,
              includeTechnicalInfo: _includeTechnicalInfo,
              deviceInfo: _includeTechnicalInfo
                  ? {
                      'appVersion': '1.0.0 (104)',
                      'os': _osLabel(),
                      'locale': _localeTag(),
                    }
                  : const {},
              screenshots: [
                for (final s in _screenshots.where((e) => !e.hasError))
                  {'name': s.name, 'sizeLabel': s.sizeLabel},
              ],
            );
      } else {
        final ticket = await ref.read(supportRepositoryProvider).submitTicket(
              subject: subject,
              category: 'Feedback',
              message: body.toString().trim(),
            );
        refId = ticket.id.isNotEmpty ? ticket.id : 'HLR-FB-2026-000128';
      }
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submittedRefId = refId;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _submitError =
            "Your feedback hasn't been sent. Please try again.";
      });
    }
  }

  void _resetForMoreFeedback() {
    _otherModuleCtrl.clear();
    _subjectCtrl.clear();
    _detailsCtrl.clear();
    setState(() {
      _experienceIndex = null;
      _selectedTypeId = null;
      _selectedModule = null;
      _includeTechnicalInfo = false;
      _allowFollowUpContact = false;
      _submittedOnce = false;
      _submitError = null;
      _submittedRefId = null;
      _screenshots.clear();
    });
  }

  String _osLabel() {
    if (kIsWeb) return 'Web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android 14',
      TargetPlatform.iOS => 'iOS 18',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  String _localeTag() => ui.PlatformDispatcher.instance.locale.toLanguageTag();

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;
    final strings = SendFeedbackStrings.forLanguage(_language);

    return PopScope(
      canPop: _allowPopOnce || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBackOrCancel();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _FeedbackTopBar(
                title: strings.appBarTitle,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onBack: _handleBackOrCancel,
              ),
              Expanded(
                child: patient == null
                    ? _FeedbackSessionExpired(
                        subtleText: subtleText,
                        onSignIn: () => context.go('/login'),
                      )
                    : _submittedRefId != null
                        ? _FeedbackThankYouView(
                            referenceId: _submittedRefId!,
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            onDone: () => Navigator.of(context).maybePop(),
                            onSendMore: _resetForMoreFeedback,
                          )
                        : isTablet
                            ? _buildTabletBody(
                                patient: patient,
                                strings: strings,
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                              )
                            : _buildMobileBody(
                                patient: patient,
                                strings: strings,
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                              ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileBody({
    required Patient patient,
    required SendFeedbackStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
      children: [
        if (_submitError != null) ...[
          _FeedbackSubmitErrorBanner(
            message: _submitError!,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onTryAgain: _submitFeedback,
            onDismiss: () => setState(() => _submitError = null),
          ),
          const SizedBox(height: 12),
        ],
        if (widget.isOffline) ...[
          _OfflineFeedbackBanner(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
          ),
          const SizedBox(height: 12),
        ],
        _FeedbackHeroCard(
          strings: strings,
          isDark: isDark,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 14),
        _ExperienceMoodCard(
          strings: strings,
          selectedIndex: _experienceIndex,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onSelect: (idx) => setState(
            () => _experienceIndex = _experienceIndex == idx ? null : idx,
          ),
        ),
        const SizedBox(height: 16),
        ..._buildFormSections(
          patient: patient,
          strings: strings,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 14),
        _NeedSpecificHelpCard(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onContactSupport: () => context.push('/support'),
        ),
        const SizedBox(height: 12),
        _PrivacyPolicyFooterNote(
          primaryColor: primaryColor,
          subtleText: subtleText,
          onTapPrivacy: () => context.push('/privacy'),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          onPressed: _isSubmitting || widget.isOffline ? null : _submitFeedback,
          icon: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(LucideIcons.sendHorizontal, size: 17),
          label: Text(_isSubmitting ? 'Submitting...' : strings.submitCta),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _handleBackOrCancel,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          child: Text(strings.cancelCta),
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required Patient patient,
    required SendFeedbackStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_submitError != null) ...[
                _FeedbackSubmitErrorBanner(
                  message: _submitError!,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  subtleText: subtleText,
                  onTryAgain: _submitFeedback,
                  onDismiss: () => setState(() => _submitError = null),
                ),
                const SizedBox(height: 14),
              ],
              if (widget.isOffline) ...[
                _OfflineFeedbackBanner(
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  subtleText: subtleText,
                ),
                const SizedBox(height: 14),
              ],
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 340,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _FeedbackHeroCard(
                          strings: strings,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                        ),
                        const SizedBox(height: 14),
                        _ExperienceMoodCard(
                          strings: strings,
                          selectedIndex: _experienceIndex,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          onSelect: (idx) => setState(
                            () => _experienceIndex =
                                _experienceIndex == idx ? null : idx,
                          ),
                        ),
                        const SizedBox(height: 14),
                        _NeedSpecificHelpCard(
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          onContactSupport: () => context.push('/support'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ..._buildFormSections(
                          patient: patient,
                          strings: strings,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                        ),
                        const SizedBox(height: 12),
                        _PrivacyPolicyFooterNote(
                          primaryColor: primaryColor,
                          subtleText: subtleText,
                          onTapPrivacy: () => context.push('/privacy'),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _isSubmitting || widget.isOffline
                              ? null
                              : _submitFeedback,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(LucideIcons.sendHorizontal, size: 17),
                          label: Text(
                            _isSubmitting ? 'Submitting...' : strings.submitCta,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: _handleBackOrCancel,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: borderColor),
                          ),
                          child: Text(strings.cancelCta),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFormSections({
    required Patient patient,
    required SendFeedbackStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final types = SendFeedbackCatalog.feedbackTypes;
    final typeErr = _typeError;
    final detailsErr = _detailsError;

    Widget typeCard(FeedbackTypeSpec spec) {
      final selected = _selectedTypeId == spec.id;
      return Expanded(
        child: Material(
          color: selected
              ? (isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2))
              : surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected
                  ? primaryColor
                  : (typeErr != null ? AppColors.error.withValues(alpha: 0.4) : borderColor),
              width: selected ? 1.3 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _selectedTypeId = spec.id),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3330)
                              : const Color(0xFFE6F7F4),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(spec.icon, size: 15, color: primaryColor),
                      ),
                      const Spacer(),
                      if (selected)
                        Icon(
                          LucideIcons.circleCheck,
                          size: 16,
                          color: primaryColor,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    spec.title,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    spec.subtitle,
                    style: TextStyle(fontSize: 11, color: subtleText, height: 1.3),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return [
      Text.rich(
        TextSpan(
          text: strings.shareTitle,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          children: const [
            TextSpan(text: ' *', style: TextStyle(color: AppColors.error)),
          ],
        ),
      ),
      const SizedBox(height: 10),
      for (var rowIdx = 0; rowIdx < types.length; rowIdx += 2) ...[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              typeCard(types[rowIdx]),
              const SizedBox(width: 10),
              typeCard(types[rowIdx + 1]),
            ],
          ),
        ),
        if (rowIdx + 2 < types.length) const SizedBox(height: 10),
      ],
      if (typeErr != null) ...[
        const SizedBox(height: 6),
        Text(
          typeErr,
          style: const TextStyle(fontSize: 11.5, color: AppColors.error),
        ),
      ],
      if (_selectedTypeId == 'bug') ...[
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.lightbulb, size: 15, color: primaryColor),
                  const SizedBox(width: 6),
                  const Text(
                    'Help us understand the issue',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '• What were you trying to do?\n'
                '• What happened instead?\n'
                '• Can you reproduce the issue?',
                style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.45),
              ),
              const SizedBox(height: 6),
              InkWell(
                onTap: () => context.push('/support'),
                child: Text(
                  'Need immediate help? Contact Support',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      Text(
        strings.moduleTitle,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 6),
      Material(
        color: surfaceColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _pickModule,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _selectedModule ?? strings.moduleHint,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: _selectedModule == null ? subtleText : null,
                      fontWeight: _selectedModule == null
                          ? FontWeight.w400
                          : FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: subtleText,
                ),
              ],
            ),
          ),
        ),
      ),
      if (_selectedModule == 'Other') ...[
        const SizedBox(height: 10),
        TextField(
          controller: _otherModuleCtrl,
          style: const TextStyle(fontSize: 13.5),
          decoration: InputDecoration(
            hintText: 'Specify the part of Healora (optional)',
            hintStyle: TextStyle(fontSize: 13, color: subtleText),
            fillColor: surfaceColor,
            constraints: const BoxConstraints(minHeight: 46),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          ),
        ),
      ],
      const SizedBox(height: 14),
      Row(
        children: [
          Text(
            strings.subjectLabel,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          const Spacer(),
          Text(
            '${_subjectCtrl.text.length}/${SendFeedbackCatalog.maxSubjectLength}',
            style: TextStyle(fontSize: 11, color: subtleText),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TextField(
        controller: _subjectCtrl,
        maxLength: SendFeedbackCatalog.maxSubjectLength,
        buildCounter: (_,
                {required currentLength, required isFocused, maxLength}) =>
            null,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: strings.subjectHint,
          hintStyle: TextStyle(fontSize: 13, color: subtleText),
          fillColor: surfaceColor,
          constraints: const BoxConstraints(minHeight: 48),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        ),
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          Text.rich(
            TextSpan(
              text: strings.detailsLabel,
              style:
                  const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              children: const [
                TextSpan(text: ' *', style: TextStyle(color: AppColors.error)),
              ],
            ),
          ),
          const Spacer(),
          Text(
            '${_detailsCtrl.text.length}/${SendFeedbackCatalog.maxDetailsLength}',
            style: TextStyle(fontSize: 11, color: subtleText),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TextField(
        controller: _detailsCtrl,
        maxLines: 4,
        maxLength: SendFeedbackCatalog.maxDetailsLength,
        buildCounter: (_,
                {required currentLength, required isFocused, maxLength}) =>
            null,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: strings.detailsHint,
          hintStyle: TextStyle(fontSize: 13, color: subtleText),
          fillColor: surfaceColor,
          constraints: const BoxConstraints(minHeight: 112),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: detailsErr != null ? AppColors.error : borderColor,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: detailsErr != null ? AppColors.error : primaryColor,
              width: 1.4,
            ),
          ),
        ),
      ),
      if (detailsErr != null) ...[
        const SizedBox(height: 5),
        Text(
          detailsErr,
          style: const TextStyle(fontSize: 11.5, color: AppColors.error),
        ),
      ],
      const SizedBox(height: 16),
      const Text(
        'Add screenshots',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 2),
      Text(
        'Optional screenshots can help us understand your feedback.',
        style: TextStyle(fontSize: 11.5, color: subtleText),
      ),
      const SizedBox(height: 8),
      if (_screenshots.isEmpty)
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: _addScreenshot,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              children: [
                Icon(LucideIcons.image, size: 18, color: primaryColor),
                const SizedBox(height: 6),
                const Text(
                  'Add Screenshot',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'JPG, JPEG or PNG · Max 5 MB per image · Up to 3 images',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: subtleText),
                ),
              ],
            ),
          ),
        )
      else ...[
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0; i < _screenshots.length; i++)
              _ScreenshotThumbTile(
                item: _screenshots[i],
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onTap: () {
                  if (_screenshots[i].hasError) return;
                  Navigator.of(context).push(
                    PageRouteBuilder<void>(
                      opaque: false,
                      pageBuilder: (_, __, ___) => FeedbackScreenshotLightbox(
                        item: _screenshots[i],
                        onDelete: () =>
                            setState(() => _screenshots.removeAt(i)),
                      ),
                    ),
                  );
                },
                onRemove: () => setState(() => _screenshots.removeAt(i)),
              ),
            if (_screenshots.length < SendFeedbackCatalog.maxScreenshots)
              InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _addScreenshot,
                child: Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_rounded, size: 22, color: primaryColor),
                      const SizedBox(height: 2),
                      Text(
                        'Add Photo',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: subtleText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        for (final s in _screenshots.where((e) => e.hasError)) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF2D161A) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  LucideIcons.circleAlert,
                  size: 15,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.errorMessage!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (_screenshots.length >= SendFeedbackCatalog.maxScreenshots) ...[
          const SizedBox(height: 6),
          Text(
            'Maximum 3 screenshots attached. Remove one to add another.',
            style: TextStyle(fontSize: 11, color: subtleText),
          ),
        ],
      ],
      const SizedBox(height: 6),
      Text(
        'Please avoid including medical records, passwords, OTPs, payment details or other sensitive personal information in your screenshots.',
        style: TextStyle(fontSize: 11, color: subtleText, height: 1.35),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Include technical information',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Help us understand technical issues by sharing basic application and device information.',
                        style: TextStyle(fontSize: 11.5, color: subtleText),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppSwitch(
                  value: _includeTechnicalInfo,
                  onChanged: (v) => setState(() => _includeTechnicalInfo = v),
                ),
              ],
            ),
            if (_includeTechnicalInfo) ...[
              const SizedBox(height: 10),
              Divider(height: 1, color: borderColor),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _DiagnosticCell(
                      label: 'App version',
                      value: '1.0.0',
                      subtleText: subtleText,
                    ),
                  ),
                  Expanded(
                    child: _DiagnosticCell(
                      label: 'Build',
                      value: '104',
                      subtleText: subtleText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: _DiagnosticCell(
                      label: 'OS',
                      value: _osLabel(),
                      subtleText: subtleText,
                    ),
                  ),
                  Expanded(
                    child: _DiagnosticCell(
                      label: 'Locale',
                      value: _localeTag(),
                      subtleText: subtleText,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () =>
            setState(() => _allowFollowUpContact = !_allowFollowUpContact),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: _allowFollowUpContact ? primaryColor : borderColor,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 22,
                height: 22,
                child: Checkbox(
                  value: _allowFollowUpContact,
                  onChanged: (v) =>
                      setState(() => _allowFollowUpContact = v == true),
                  activeColor: primaryColor,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'You may contact me about this feedback.',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _allowFollowUpContact
                          ? 'Follow-up contact: ${patient.email}'
                          : 'We may use your account email to better understand your suggestions.',
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

class _FeedbackTopBar extends StatelessWidget {
  const _FeedbackTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
    required this.onBack,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onBack;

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
                onTap: onBack,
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

class _FeedbackHeroCard extends StatelessWidget {
  const _FeedbackHeroCard({
    required this.strings,
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
  });

  final SendFeedbackStrings strings;
  final bool isDark;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.heroEyebrow,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.heroTitle,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  strings.heroSubtitle,
                  style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103F3B) : Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.messageSquare,
              size: 18,
              color: primaryColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExperienceMoodCard extends StatelessWidget {
  const _ExperienceMoodCard({
    required this.strings,
    required this.selectedIndex,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onSelect,
  });

  final SendFeedbackStrings strings;
  final int? selectedIndex;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    const moods = [
      (
        icon: LucideIcons.angry,
        label: 'Very Poor',
        note: "We're sorry your experience wasn't great.",
      ),
      (
        icon: LucideIcons.frown,
        label: 'Poor',
        note: "We'd love to understand what went wrong.",
      ),
      (
        icon: LucideIcons.meh,
        label: 'Average',
        note: 'Tell us how we can improve your experience.',
      ),
      (
        icon: LucideIcons.smile,
        label: 'Good',
        note: "We're glad you're enjoying Healora.",
      ),
      (
        icon: LucideIcons.laugh,
        label: 'Excellent',
        note: "Thank you! We're happy Healora is helpful to you.",
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.experienceTitle,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            strings.experienceSubtitle,
            style: TextStyle(fontSize: 11.5, color: subtleText),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (var i = 0; i < moods.length; i++) ...[
                Expanded(
                  child: Material(
                    color: selectedIndex == i
                        ? (isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFDFF7F2))
                        : (isDark
                            ? AppColors.darkSurfaceAlt
                            : const Color(0xFFF8FAFC)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: selectedIndex == i ? primaryColor : borderColor,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => onSelect(i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 9,
                          horizontal: 2,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              moods[i].icon,
                              size: 20,
                              color:
                                  selectedIndex == i ? primaryColor : subtleText,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              moods[i].label,
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: selectedIndex == i
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selectedIndex == i ? primaryColor : null,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                if (i < moods.length - 1) const SizedBox(width: 6),
              ],
            ],
          ),
          if (selectedIndex != null) ...[
            const SizedBox(height: 10),
            Text(
              moods[selectedIndex!].note,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: primaryColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScreenshotThumbTile extends StatelessWidget {
  const _ScreenshotThumbTile({
    required this.item,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
    required this.onRemove,
  });

  final FeedbackScreenshotItem item;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            width: 88,
            height: 88,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : const Color(0xFFDFF7F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: item.hasError ? AppColors.error : borderColor,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (item.bytes != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      item.bytes!,
                      width: 38,
                      height: 38,
                      fit: BoxFit.cover,
                    ),
                  )
                else
                  Icon(
                    LucideIcons.image,
                    size: 22,
                    color: item.hasError ? AppColors.error : primaryColor,
                  ),
                const SizedBox(height: 5),
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  item.sizeLabel,
                  style: TextStyle(fontSize: 9.5, color: subtleText),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          top: 3,
          right: 3,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color: surfaceColor,
                shape: BoxShape.circle,
                border: Border.all(color: borderColor),
              ),
              child: const Icon(Icons.close_rounded, size: 13),
            ),
          ),
        ),
      ],
    );
  }
}

class _DiagnosticCell extends StatelessWidget {
  const _DiagnosticCell({
    required this.label,
    required this.value,
    required this.subtleText,
  });

  final String label;
  final String value;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text('$label: ', style: TextStyle(fontSize: 11, color: subtleText)),
        Flexible(
          child: Text(
            value,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    );
  }
}

class _NeedSpecificHelpCard extends StatelessWidget {
  const _NeedSpecificHelpCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onContactSupport,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0A2E2B) : const Color(0xFFD5F5EE),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF103F3B) : Colors.white,
              shape: BoxShape.circle,
            ),
            child: Icon(
              LucideIcons.headphones,
              size: 16,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Need help with a specific issue?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'If you need assistance with your account or a problem in the app, create a support request instead.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: onContactSupport,
                  style: OutlinedButton.styleFrom(
                    backgroundColor: surfaceColor,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Contact Support',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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

class _PrivacyPolicyFooterNote extends StatelessWidget {
  const _PrivacyPolicyFooterNote({
    required this.primaryColor,
    required this.subtleText,
    required this.onTapPrivacy,
  });

  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTapPrivacy;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          'Your feedback will be used to improve Healora. Please do not include unnecessary personal or medical information.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: subtleText, height: 1.35),
        ),
        const SizedBox(height: 2),
        InkWell(
          onTap: onTapPrivacy,
          child: Text(
            'Privacy Policy',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: primaryColor,
            ),
          ),
        ),
      ],
    );
  }
}

class _FeedbackThankYouView extends StatelessWidget {
  const _FeedbackThankYouView({
    required this.referenceId,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onDone,
    required this.onSendMore,
  });

  final String referenceId;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onDone;
  final VoidCallback onSendMore;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.circleCheck,
                  size: 28,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Thank you for your feedback!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                'Your feedback has been received. We appreciate you taking the time to help improve Healora.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
              ),
              const SizedBox(height: 16),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reference ID',
                          style: TextStyle(fontSize: 10.5, color: subtleText),
                        ),
                        Text(
                          referenceId,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: referenceId),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Copied $referenceId.'),
                            ),
                          );
                        }
                      },
                      icon: Icon(LucideIcons.copy, size: 17, color: primaryColor),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: onDone,
                  child: const Text('Done'),
                ),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: onSendMore,
                child: Text(
                  'Send More Feedback',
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
    );
  }
}

class _FeedbackSubmitErrorBanner extends StatelessWidget {
  const _FeedbackSubmitErrorBanner({
    required this.message,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTryAgain,
    required this.onDismiss,
  });

  final String message;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTryAgain;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2D161A) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.error.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                LucideIcons.circleAlert,
                size: 16,
                color: AppColors.error,
              ),
              SizedBox(width: 8),
              Text(
                "Couldn't submit your feedback",
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            message,
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FilledButton(
                onPressed: onTryAgain,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                child: const Text('Try Again', style: TextStyle(fontSize: 12)),
              ),
              const SizedBox(width: 8),
              OutlinedButton(
                onPressed: onDismiss,
                style: OutlinedButton.styleFrom(
                  backgroundColor: surfaceColor,
                  minimumSize: const Size(0, 34),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  side: BorderSide(color: borderColor),
                ),
                child: const Text(
                  'Continue Editing',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OfflineFeedbackBanner extends StatelessWidget {
  const _OfflineFeedbackBanner({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.wifiOff, size: 17, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "You're offline. You can continue writing your feedback, but you'll need an internet connection to submit.",
              style: TextStyle(fontSize: 11.5, color: subtleText, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _FeedbackSessionExpired extends StatelessWidget {
  const _FeedbackSessionExpired({
    required this.subtleText,
    required this.onSignIn,
  });

  final Color subtleText;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.lock,
                size: 24,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Your session has expired.',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Your unsent feedback and screenshots were cleared. Please sign in again to continue.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onSignIn,
                child: const Text('Sign In Again'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
