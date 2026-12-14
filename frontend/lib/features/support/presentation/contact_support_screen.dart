import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/support/presentation/contact_support_subscreens.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/help_centre_subscreens.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum _SupportScreenPhase { form, submitting, confirmation, error }

/// Dedicated Contact Support experience matching the Healora Figma specification
/// with category/issue pickers, contextual guides, validated attachments,
/// optional technical & device diagnostics, review modal, and confirmation view.
class ContactSupportScreen extends ConsumerStatefulWidget {
  const ContactSupportScreen({
    super.key,
    this.isOffline = false,
  });

  final bool isOffline;

  @override
  ConsumerState<ContactSupportScreen> createState() =>
      _ContactSupportScreenState();
}

class _ContactSupportScreenState extends ConsumerState<ContactSupportScreen> {
  static const String _langPrefKey = 'healora_app_language';

  final TextEditingController _subjectCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _stepsCtrl = TextEditingController();
  final TextEditingController _expectedCtrl = TextEditingController();
  final TextEditingController _actualCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  String _language = 'English';
  SupportCategorySpec? _selectedCategory;
  String? _selectedIssueType;
  bool _subjectTouched = false;
  bool _descTouched = false;
  bool _includeDeviceInfo = false;
  bool _reviewedSensitive = false;
  bool _allowPopOnce = false;

  final List<SupportAttachmentItem> _attachments = [];
  bool _showLimitBanner = false;
  String? _failedUploadName;

  _SupportScreenPhase _phase = _SupportScreenPhase.form;
  int _submitStage = 0; // 0: preparing, 1: uploading, 2: creating
  double _uploadProgress = 0.0;
  RecentSupportRequest? _submittedTicket;
  String? _submitErrorMessage;

  @override
  void initState() {
    super.initState();
    _subjectCtrl.addListener(_onFieldChanged);
    _descCtrl.addListener(_onFieldChanged);
    _loadLanguage();
  }

  @override
  void dispose() {
    _subjectCtrl.removeListener(_onFieldChanged);
    _descCtrl.removeListener(_onFieldChanged);
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    _stepsCtrl.dispose();
    _expectedCtrl.dispose();
    _actualCtrl.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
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
    if (_phase == _SupportScreenPhase.confirmation) return false;
    return _selectedCategory != null ||
        _selectedIssueType != null ||
        _subjectCtrl.text.trim().isNotEmpty ||
        _descCtrl.text.trim().isNotEmpty ||
        _attachments.isNotEmpty;
  }

  String? get _subjectError {
    if (!_subjectTouched) return null;
    if (_subjectCtrl.text.trim().length <
        ContactSupportCatalog.minSubjectLength) {
      return 'Subject must be at least ${ContactSupportCatalog.minSubjectLength} characters.';
    }
    return null;
  }

  String? get _descError {
    if (!_descTouched) return null;
    if (_descCtrl.text.trim().length <
        ContactSupportCatalog.minDescriptionLength) {
      return 'Please enter at least ${ContactSupportCatalog.minDescriptionLength} characters describing the issue.';
    }
    return null;
  }

  bool get _isFormReady {
    return _selectedCategory != null &&
        _selectedIssueType != null &&
        _subjectCtrl.text.trim().length >=
            ContactSupportCatalog.minSubjectLength &&
        _descCtrl.text.trim().length >=
            ContactSupportCatalog.minDescriptionLength &&
        _attachments.every((a) => !a.hasError) &&
        _reviewedSensitive &&
        !widget.isOffline;
  }

  String _osLabel() {
    if (kIsWeb) return 'Web Browser';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android',
      TargetPlatform.iOS => 'iOS',
      TargetPlatform.windows => 'Windows',
      TargetPlatform.macOS => 'macOS',
      TargetPlatform.linux => 'Linux',
      TargetPlatform.fuchsia => 'Fuchsia',
    };
  }

  String _deviceModelLabel() {
    if (kIsWeb) return 'Healora Web Client';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'Android Device',
      TargetPlatform.iOS => 'iPhone / iOS Device',
      _ => 'Desktop Client',
    };
  }

  String _localeTag() {
    return ui.PlatformDispatcher.instance.locale.toLanguageTag();
  }

  Future<void> _handleCancelOrBack() async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).maybePop();
      return;
    }
    final discard = await showDiscardSupportRequestSheet(context);
    if (discard && mounted) {
      setState(() => _allowPopOnce = true);
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _pickCategory() async {
    final chosen = await showSelectSupportCategorySheet(
      context,
      selected: _selectedCategory,
    );
    if (chosen == null || !mounted) return;
    setState(() {
      if (_selectedCategory?.id != chosen.id) {
        _selectedIssueType = null;
      }
      _selectedCategory = chosen;
    });
  }

  Future<void> _pickIssueType() async {
    var cat = _selectedCategory;
    if (cat == null) {
      cat = await showSelectSupportCategorySheet(
        context,
        selected: null,
      );
      if (cat == null || !mounted) return;
      setState(() => _selectedCategory = cat);
    }
    if (!mounted) return;
    final issue = await showSelectIssueTypeSheet(
      context,
      category: cat,
      selected: _selectedIssueType,
    );
    if (issue != null && mounted) {
      setState(() => _selectedIssueType = issue);
    }
  }

  Future<void> _addAttachment() async {
    final validCount = _attachments.where((a) => !a.hasError).length;
    if (validCount >= ContactSupportCatalog.maxAttachments) {
      setState(() => _showLimitBanner = true);
      return;
    }
    final source = await showAddAttachmentSourceSheet(context);
    if (source == null || !mounted) return;

    if (source == AttachmentPickSource.samplePdf) {
      setState(() {
        _showLimitBanner = false;
        _attachments.add(
          const SupportAttachmentItem(
            name: 'receipt-summary.pdf',
            extensionLabel: 'PDF',
            sizeBytes: 420 * 1024,
          ),
        );
      });
      return;
    }

    try {
      final XFile? file = await _picker.pickImage(
        source: source == AttachmentPickSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      final bytes = await file.readAsBytes();
      final name = file.name.isEmpty ? 'attachment.png' : file.name;
      final dot = name.lastIndexOf('.');
      final ext = (dot >= 0 ? name.substring(dot + 1) : 'PNG').toUpperCase();
      String? err;
      if (ext != 'JPG' && ext != 'JPEG' && ext != 'PNG' && ext != 'PDF') {
        err =
            'Unsupported file format. Please choose JPG, PNG or PDF.';
      } else if (bytes.length > ContactSupportCatalog.maxFileBytes) {
        err =
            'This file exceeds the 5 MB limit. Please select a smaller file.';
      }
      if (!mounted) return;
      setState(() {
        _showLimitBanner = false;
        _attachments.add(
          SupportAttachmentItem(
            name: name,
            extensionLabel: ext,
            sizeBytes: bytes.length,
            bytes: err == null ? bytes : null,
            errorMessage: err,
          ),
        );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _failedUploadName = 'profile-error.png';
      });
    }
  }

  Future<void> _handleSubmitTap() async {
    setState(() {
      _subjectTouched = true;
      _descTouched = true;
    });
    if (!_isFormReady) return;

    final cat = _selectedCategory!;
    final issue = _selectedIssueType!;
    final validFiles = _attachments.where((a) => !a.hasError).toList();
    final attSummary = validFiles.isEmpty
        ? 'None'
        : validFiles.length == 1
            ? '${validFiles.first.name} (${validFiles.first.formattedSize.split(' · ').first})'
            : '${validFiles.length} files attached';

    final confirmed = await showReviewSupportRequestSheet(
      context,
      category: cat.title,
      issueType: issue,
      subject: _subjectCtrl.text.trim(),
      attachmentSummary: attSummary,
      includeDeviceInfo: _includeDeviceInfo,
    );
    if (!confirmed || !mounted) return;

    await _executeSubmit();
  }

  Future<void> _executeSubmit() async {
    final cat = _selectedCategory!;
    final issue = _selectedIssueType!;
    final validFiles = _attachments.where((a) => !a.hasError).toList();

    setState(() {
      _phase = _SupportScreenPhase.submitting;
      _submitStage = 0;
      _uploadProgress = 0.15;
      _submitErrorMessage = null;
    });

    try {
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (!mounted) return;
      setState(() {
        _submitStage = 1;
        _uploadProgress = 0.65;
      });

      final messageBuffer = StringBuffer()
        ..writeln('Issue Type: $issue')
        ..writeln(_descCtrl.text.trim());
      if (cat.id == 'technical_issues') {
        if (_stepsCtrl.text.trim().isNotEmpty) {
          messageBuffer.writeln('\nSteps to reproduce:\n${_stepsCtrl.text.trim()}');
        }
        if (_expectedCtrl.text.trim().isNotEmpty) {
          messageBuffer.writeln('\nExpected:\n${_expectedCtrl.text.trim()}');
        }
        if (_actualCtrl.text.trim().isNotEmpty) {
          messageBuffer.writeln('\nActual:\n${_actualCtrl.text.trim()}');
        }
      }
      if (validFiles.isNotEmpty) {
        messageBuffer.writeln(
          '\nAttachments: ${validFiles.map((e) => e.name).join(', ')}',
        );
      }
      if (_includeDeviceInfo) {
        messageBuffer.writeln(
          '\nDevice: ${_deviceModelLabel()} (${_osLabel()}, v1.0.0+104, ${_localeTag()})',
        );
      }

      if (!mounted) return;
      setState(() {
        _submitStage = 2;
        _uploadProgress = 0.92;
      });

      RecentSupportRequest localRecord;
      if (!kUseMockData) {
        localRecord =
            await ref.read(phase3ApiServiceProvider).submitSupportTicket(
          subject: _subjectCtrl.text.trim(),
          category: cat.title,
          message: messageBuffer.toString().trim(),
          issueType: issue,
          attachments: [
            for (final att in validFiles)
              {
                'name': att.name,
                'sizeLabel': '${att.extensionLabel} · ${att.formattedSize}',
                'isPdf': att.extensionLabel.toUpperCase() == 'PDF',
              },
          ],
          deviceInfo: _includeDeviceInfo
              ? {
                  'os': _osLabel(),
                  'deviceModel': _deviceModelLabel(),
                  'appVersion': 'v1.0.0+104',
                  'locale': _localeTag(),
                }
              : const {},
          idempotencyKey:
              'sup-${cat.id}-${_subjectCtrl.text.trim().hashCode}',
        );
      } else {
        final ticket = await ref.read(supportRepositoryProvider).submitTicket(
              subject: _subjectCtrl.text.trim(),
              category: cat.title,
              message: messageBuffer.toString().trim(),
            );
        localRecord = RecentSupportRequest(
          id: ticket.id,
          subject: ticket.subject,
          status: 'Open',
          updatedAt: DateFormat('d MMM yyyy, h:mm a').format(ticket.createdAt),
          category: ticket.category,
          issueType: issue,
          message: ticket.message,
          attachmentCount: validFiles.length,
        );
      }
      await recordSupportTicketLocally(localRecord);
      if (!mounted) return;
      setState(() {
        _uploadProgress = 1.0;
        _submittedTicket = localRecord;
        _phase = _SupportScreenPhase.confirmation;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _submitErrorMessage = e.message;
        _phase = _SupportScreenPhase.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitErrorMessage =
            'Your request could not be submitted. Please try again. Your form details and attachments are preserved.';
        _phase = _SupportScreenPhase.error;
      });
    }
  }

  Future<void> _openTicketsSheet() async {
    final tickets = await loadRecentSupportTickets();
    if (!mounted) return;
    await showMySupportTicketsSheet(
      context,
      tickets: tickets,
      onContactSupport: () {},
    );
  }

  void _openDeviceInfo() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SupportDeviceInfoScreen(
          osLabel: _osLabel(),
          deviceModel: _deviceModelLabel(),
          localeTag: _localeTag(),
        ),
      ),
    );
  }

  void _openAttachmentPreview(SupportAttachmentItem att) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        pageBuilder: (_, __, ___) => SupportAttachmentLightbox(attachment: att),
      ),
    );
  }

  void _backToHelpCentre() {
    final router = GoRouter.maybeOf(context);
    if (router != null && router.canPop()) {
      router.pop();
    } else if (router != null) {
      router.push('/help-centre');
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final patient = authState.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;
    final strings = ContactSupportStrings.forLanguage(_language);

    return PopScope(
      canPop: _allowPopOnce || !_hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleCancelOrBack();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _SupportTopBar(
                title: _phase == _SupportScreenPhase.confirmation
                    ? 'Confirmation'
                    : strings.appBarTitle,
                cancelLabel: strings.cancel,
                showCancel: _phase == _SupportScreenPhase.form,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                onBack: _phase == _SupportScreenPhase.confirmation
                    ? _backToHelpCentre
                    : _handleCancelOrBack,
                onCancel: _handleCancelOrBack,
              ),
              Expanded(
                child: switch (_phase) {
                  _SupportScreenPhase.submitting => _buildSubmittingView(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                  _SupportScreenPhase.confirmation => _buildConfirmationView(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      isDark: isDark,
                    ),
                  _SupportScreenPhase.error => _buildErrorView(
                      borderColor: borderColor,
                      subtleText: subtleText,
                    ),
                  _SupportScreenPhase.form => patient == null
                      ? _buildSessionExpiredView(subtleText: subtleText)
                      : isTablet
                          ? _buildTabletForm(
                              patient: patient,
                              strings: strings,
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              primaryColor: primaryColor,
                              subtleText: subtleText,
                            )
                          : _buildMobileForm(
                              patient: patient,
                              strings: strings,
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              primaryColor: primaryColor,
                              subtleText: subtleText,
                            ),
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMobileForm({
    required Patient patient,
    required ContactSupportStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
      children: [
        if (widget.isOffline) ...[
          _OfflineSupportBanner(
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
          ),
          const SizedBox(height: 12),
        ] else ...[
          _SupportHeroCard(strings: strings, isDark: isDark),
          const SizedBox(height: 12),
        ],
        _QuickSupportPair(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onBrowseFaqs: () => context.push('/faqs'),
          onMyTickets: _openTicketsSheet,
        ),
        const SizedBox(height: 12),
        _UrgentMedicalNotice(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 12),
        _PatientAccountCard(
          patient: patient,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 16),
        ..._buildFormFieldsColumn(
          strings: strings,
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
        ),
        const SizedBox(height: 14),
        _UpdatesAndPrivacyCards(
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onViewPrivacy: () => context.push('/privacy'),
        ),
        const SizedBox(height: 12),
        _SensitiveReviewCheckbox(
          checked: _reviewedSensitive,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          onChanged: (v) => setState(() => _reviewedSensitive = v),
        ),
        const SizedBox(height: 16),
        FilledButton(
          key: const Key('submitSupportButton'),
          onPressed: _isFormReady ? _handleSubmitTap : null,
          child: Text(strings.submitRequest),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _handleCancelOrBack,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          child: Text(strings.cancel),
        ),
      ],
    );
  }

  Widget _buildTabletForm({
    required Patient patient,
    required ContactSupportStrings strings,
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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 340,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.isOffline) ...[
                      _OfflineSupportBanner(
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                      ),
                      const SizedBox(height: 12),
                    ],
                    _SupportHeroCard(strings: strings, isDark: isDark),
                    const SizedBox(height: 12),
                    _QuickSupportPair(
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onBrowseFaqs: () => context.push('/faqs'),
                      onMyTickets: _openTicketsSheet,
                    ),
                    const SizedBox(height: 12),
                    _PatientAccountCard(
                      patient: patient,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 12),
                    _UrgentMedicalNotice(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 12),
                    _UpdatesAndPrivacyCards(
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      onViewPrivacy: () => context.push('/privacy'),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 24),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._buildFormFieldsColumn(
                      strings: strings,
                      isDark: isDark,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                    ),
                    const SizedBox(height: 14),
                    _SensitiveReviewCheckbox(
                      checked: _reviewedSensitive,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      onChanged: (v) =>
                          setState(() => _reviewedSensitive = v),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton(
                            key: const Key('submitSupportButton'),
                            onPressed: _isFormReady ? _handleSubmitTap : null,
                            child: Text(strings.submitRequest),
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton(
                          onPressed: _handleCancelOrBack,
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(color: borderColor),
                          ),
                          child: Text(strings.cancel),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildFormFieldsColumn({
    required ContactSupportStrings strings,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final cat = _selectedCategory;
    final suggestedGuides = cat == null
        ? const <HelpGuideItem>[]
        : cat.suggestedGuideIds
            .map(HelpCentreCatalog.guideById)
            .whereType<HelpGuideItem>()
            .toList();
    final subjectErr = _subjectError;
    final descErr = _descError;

    return [
      _FieldLabel(label: strings.categoryLabel, requiredField: true),
      const SizedBox(height: 6),
      _PickerFieldBox(
        text: cat?.title ?? 'Select a category',
        isPlaceholder: cat == null,
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        subtleText: subtleText,
        onTap: _pickCategory,
      ),
      const SizedBox(height: 14),
      const _FieldLabel(label: 'Issue Type', requiredField: true),
      const SizedBox(height: 6),
      _PickerFieldBox(
        text: _selectedIssueType ?? 'Select an issue type',
        isPlaceholder: _selectedIssueType == null,
        surfaceColor: surfaceColor,
        borderColor: borderColor,
        subtleText: subtleText,
        onTap: _pickIssueType,
      ),
      if (suggestedGuides.isNotEmpty) ...[
        const SizedBox(height: 14),
        const Text(
          'These guides might help',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              for (var i = 0; i < suggestedGuides.length; i++) ...[
                InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () =>
                      showHelpGuideReaderSheet(context, suggestedGuides[i]),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    child: Row(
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
                          child: Icon(
                            LucideIcons.bookOpen,
                            size: 15,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                suggestedGuides[i].title,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                suggestedGuides[i].readTime,
                                style: TextStyle(
                                  fontSize: 11,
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
                if (i < suggestedGuides.length - 1)
                  Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
      ],
      const SizedBox(height: 14),
      Row(
        children: [
          _FieldLabel(label: strings.subjectLabel, requiredField: true),
          const Spacer(),
          Text(
            '${_subjectCtrl.text.length}/${ContactSupportCatalog.maxSubjectLength}',
            style: TextStyle(fontSize: 11, color: subtleText),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TextField(
        key: const Key('supportSubjectField'),
        controller: _subjectCtrl,
        maxLength: ContactSupportCatalog.maxSubjectLength,
        onTapOutside: (_) {
          if (!_subjectTouched && _subjectCtrl.text.isNotEmpty) {
            setState(() => _subjectTouched = true);
          }
        },
        onEditingComplete: () => setState(() => _subjectTouched = true),
        buildCounter: (
          _, {
          required currentLength,
          required isFocused,
          maxLength,
        }) =>
            null,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: strings.subjectHint,
          hintStyle: TextStyle(fontSize: 13, color: subtleText),
          fillColor: surfaceColor,
          constraints: const BoxConstraints(minHeight: 48),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: subjectErr != null ? AppColors.error : borderColor,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: subjectErr != null ? AppColors.error : primaryColor,
              width: 1.4,
            ),
          ),
        ),
      ),
      if (subjectErr != null) ...[
        const SizedBox(height: 5),
        Row(
          children: [
            const Icon(
              LucideIcons.circleAlert,
              size: 13,
              color: AppColors.error,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                subjectErr,
                style: const TextStyle(fontSize: 11.5, color: AppColors.error),
              ),
            ),
          ],
        ),
      ],
      const SizedBox(height: 14),
      Row(
        children: [
          _FieldLabel(label: strings.descriptionLabel, requiredField: true),
          const Spacer(),
          Text(
            '${_descCtrl.text.length}/${ContactSupportCatalog.maxDescriptionLength}',
            style: TextStyle(fontSize: 11, color: subtleText),
          ),
        ],
      ),
      const SizedBox(height: 6),
      TextField(
        key: const Key('supportMessageField'),
        controller: _descCtrl,
        maxLines: 4,
        maxLength: ContactSupportCatalog.maxDescriptionLength,
        onTapOutside: (_) {
          if (!_descTouched && _descCtrl.text.isNotEmpty) {
            setState(() => _descTouched = true);
          }
        },
        buildCounter: (
          _, {
          required currentLength,
          required isFocused,
          maxLength,
        }) =>
            null,
        style: const TextStyle(fontSize: 13.5),
        decoration: InputDecoration(
          hintText: 'Explain what happened and what you were trying to do.',
          hintStyle: TextStyle(fontSize: 13, color: subtleText),
          fillColor: surfaceColor,
          constraints: const BoxConstraints(minHeight: 112),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: descErr != null ? AppColors.error : borderColor,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(
              color: descErr != null ? AppColors.error : primaryColor,
              width: 1.4,
            ),
          ),
        ),
      ),
      if (descErr != null) ...[
        const SizedBox(height: 5),
        Row(
          children: [
            const Icon(
              LucideIcons.circleAlert,
              size: 13,
              color: AppColors.error,
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                descErr,
                style: const TextStyle(fontSize: 11.5, color: AppColors.error),
              ),
            ),
          ],
        ),
      ],
      if (cat?.id == 'technical_issues') ...[
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Additional technical details (optional)',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              Text(
                'Steps to reproduce',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: subtleText,
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _stepsCtrl,
                maxLines: 2,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: '1. Open Settings...',
                  constraints: BoxConstraints(minHeight: 60),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Expected behavior',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: subtleText,
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _expectedCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'What should have happened?',
                  constraints: BoxConstraints(minHeight: 44),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Actual behavior',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: subtleText,
                ),
              ),
              const SizedBox(height: 4),
              TextField(
                controller: _actualCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: 'What happened instead?',
                  constraints: BoxConstraints(minHeight: 44),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 16),
      const Text(
        'Attachments',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 2),
      Text(
        'Add screenshots that help explain your issue.',
        style: TextStyle(fontSize: 11.5, color: subtleText),
      ),
      const SizedBox(height: 8),
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _addAttachment,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              Icon(LucideIcons.paperclip, size: 18, color: primaryColor),
              const SizedBox(height: 6),
              const Text(
                'Add Attachment',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                'JPG, PNG or PDF · Max 5 MB per file · Up to 3 files',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: subtleText),
              ),
            ],
          ),
        ),
      ),
      if (_failedUploadName != null) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF2D161A) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: AppColors.error.withValues(alpha: 0.35),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    LucideIcons.circleAlert,
                    size: 16,
                    color: AppColors.error,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Upload failed: $_failedUploadName',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'The file could not be uploaded. You can retry or remove it to submit without this attachment.',
                style: TextStyle(fontSize: 11.5, color: subtleText),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  FilledButton(
                    onPressed: () {
                      setState(() => _failedUploadName = null);
                      _addAttachment();
                    },
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text(
                      'Retry Upload',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => _failedUploadName = null),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      side: BorderSide(color: borderColor),
                    ),
                    child: const Text(
                      'Remove Attachment',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
      if (_showLimitBanner) ...[
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: borderColor),
          ),
          child: Text(
            'Maximum of ${ContactSupportCatalog.maxAttachments} attachments reached. Remove one to add another.',
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
        ),
      ],
      for (var i = 0; i < _attachments.length; i++) ...[
        const SizedBox(height: 8),
        _AttachmentRowCard(
          item: _attachments[i],
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          subtleText: subtleText,
          onTap: _attachments[i].hasError
              ? null
              : () => _openAttachmentPreview(_attachments[i]),
          onRemove: () => setState(() {
            _attachments.removeAt(i);
            _showLimitBanner = false;
          }),
        ),
      ],
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Include device information',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Share basic technical information to help troubleshoot application issues.',
                        style: TextStyle(fontSize: 11.5, color: subtleText),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                AppSwitch(
                  value: _includeDeviceInfo,
                  onChanged: (v) => setState(() => _includeDeviceInfo = v),
                ),
              ],
            ),
            if (_includeDeviceInfo) ...[
              const SizedBox(height: 8),
              InkWell(
                onTap: _openDeviceInfo,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Details',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 2),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: primaryColor,
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _buildSubmittingView({
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    final validFiles = _attachments.where((a) => !a.hasError).toList();
    final steps = [
      'Preparing your request',
      if (validFiles.isNotEmpty) 'Uploading attachments',
      'Creating your support ticket',
    ];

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
                  validFiles.isNotEmpty
                      ? LucideIcons.cloudUpload
                      : LucideIcons.refreshCw,
                  size: 26,
                  color: primaryColor,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                validFiles.isNotEmpty && _submitStage <= 1
                    ? 'Uploading attachments...'
                    : 'Submitting your request...',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                validFiles.isNotEmpty && _submitStage <= 1
                    ? '${validFiles.first.name} (${(_uploadProgress * 100).round()}%)'
                    : 'Creating your support ticket securely.',
                style: TextStyle(fontSize: 12.5, color: subtleText),
              ),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: _uploadProgress,
                  minHeight: 5,
                  backgroundColor: borderColor,
                  valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    for (var i = 0; i < steps.length; i++) ...[
                      Row(
                        children: [
                          Icon(
                            i < _submitStage
                                ? LucideIcons.circleCheck
                                : LucideIcons.clock,
                            size: 16,
                            color: i <= _submitStage
                                ? primaryColor
                                : subtleText,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            steps[i],
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: i == _submitStage
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      if (i < steps.length - 1) const SizedBox(height: 10),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmationView({
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
    required bool isDark,
  }) {
    final t = _submittedTicket;
    if (t == null) return const SizedBox.shrink();

    final rows = [
      ('Ticket ID', t.id),
      ('Subject', t.subject),
      ('Category', t.category),
      ('Status', t.status),
      ('Submitted', t.updatedAt),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 36),
      children: [
        Center(
          child: Container(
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
        ),
        const SizedBox(height: 12),
        Text(
          'SUPPORT REQUEST CONFIRMED',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.8,
            color: primaryColor,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Request submitted successfully!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          'Your support request has been created. You can track its progress in My Support Tickets.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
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
              for (var i = 0; i < rows.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Text(
                        rows[i].$1,
                        style: TextStyle(fontSize: 12, color: subtleText),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: rows[i].$1 == 'Status'
                              ? Container(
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
                                    rows[i].$2,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: primaryColor,
                                    ),
                                  ),
                                )
                              : Text(
                                  rows[i].$2,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < rows.length - 1) Divider(height: 1, color: borderColor),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        FilledButton(
          onPressed: () => context.push('/support-tickets/${t.id}'),
          child: const Text('View Support Ticket'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _backToHelpCentre,
          style: OutlinedButton.styleFrom(
            side: BorderSide(color: borderColor),
          ),
          child: const Text('Back to Help Centre'),
        ),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: _openTicketsSheet,
            child: Text(
              'View All Tickets',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView({
    required Color borderColor,
    required Color subtleText,
  }) {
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
                color: AppColors.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.circleAlert,
                size: 26,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Couldn't submit your request.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              _submitErrorMessage ??
                  'Your request could not be submitted. Please try again. Your form details and attachments are preserved.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _executeSubmit,
                child: const Text('Retry'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () =>
                    setState(() => _phase = _SupportScreenPhase.form),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                child: const Text('Continue Editing'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSessionExpiredView({required Color subtleText}) {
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
              'Your session has expired',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'For your security, temporary support details have been cleared. Please sign in again to submit a support request.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => context.go('/login'),
                child: const Text('Sign In'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportTopBar extends StatelessWidget {
  const _SupportTopBar({
    required this.title,
    required this.cancelLabel,
    required this.showCancel,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onBack,
    required this.onCancel,
  });

  final String title;
  final String cancelLabel;
  final bool showCancel;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final VoidCallback onBack;
  final VoidCallback onCancel;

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
            if (showCancel)
              TextButton(
                onPressed: onCancel,
                child: Text(
                  cancelLabel,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: primaryColor,
                  ),
                ),
              )
            else
              const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}

class _SupportHeroCard extends StatelessWidget {
  const _SupportHeroCard({
    required this.strings,
    required this.isDark,
  });

  final ContactSupportStrings strings;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0B554A), Color(0xFF083E37)]
              : const [Color(0xFF0A7465), Color(0xFF075C50)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                strings.heroEyebrow,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
              const Spacer(),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  LucideIcons.headphones,
                  size: 16,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            strings.heroTitle,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            strings.heroSubtitle,
            style: TextStyle(
              fontSize: 12.5,
              color: Colors.white.withValues(alpha: 0.88),
              height: 1.38,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickSupportPair extends StatelessWidget {
  const _QuickSupportPair({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onBrowseFaqs,
    required this.onMyTickets,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onBrowseFaqs;
  final VoidCallback onMyTickets;

  @override
  Widget build(BuildContext context) {
    Widget card(
      IconData icon,
      String title,
      String subtitle,
      VoidCallback onTap,
    ) {
      return Expanded(
        child: Material(
          color: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                    child: Icon(icon, size: 16, color: primaryColor),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11.5, color: subtleText),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          card(
            LucideIcons.helpCircle,
            'Browse FAQs',
            'Find quick answers.',
            onBrowseFaqs,
          ),
          const SizedBox(width: 10),
          card(
            LucideIcons.ticket,
            'My Tickets',
            'Track your requests.',
            onMyTickets,
          ),
        ],
      ),
    );
  }
}

class _UrgentMedicalNotice extends StatelessWidget {
  const _UrgentMedicalNotice({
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
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(LucideIcons.info, size: 17, color: subtleText),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Need urgent medical help?',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  'Healora support handles application-related issues and is not an emergency medical service. If you are experiencing a medical emergency, contact your local emergency services.',
                  style:
                      TextStyle(fontSize: 11.5, color: subtleText, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineSupportBanner extends StatelessWidget {
  const _OfflineSupportBanner({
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
              "You're offline. Connect to the internet to submit your support request.",
              style: TextStyle(fontSize: 12, color: subtleText),
            ),
          ),
        ],
      ),
    );
  }
}

class _PatientAccountCard extends StatelessWidget {
  const _PatientAccountCard({
    required this.patient,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final Patient patient;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  String get _initials {
    final parts = patient.fullName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
    }
    return patient.fullName.isNotEmpty
        ? patient.fullName.substring(0, 1).toUpperCase()
        : 'P';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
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
              CircleAvatar(
                radius: 19,
                backgroundColor: isDark
                    ? const Color(0xFF0E3E3A)
                    : const Color(0xFFDFF7F2),
                child: Text(
                  _initials,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: primaryColor,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            patient.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? AppColors.darkSurfaceAlt
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Patient Account',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: subtleText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      patient.email,
                      style: TextStyle(fontSize: 12, color: subtleText),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Your request will be associated with your Healora account.',
            style: TextStyle(fontSize: 11.5, color: subtleText),
          ),
        ],
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({
    required this.label,
    this.requiredField = false,
  });

  final String label;
  final bool requiredField;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        text: label,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        children: requiredField
            ? const [
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.error),
                ),
              ]
            : const [],
      ),
    );
  }
}

class _PickerFieldBox extends StatelessWidget {
  const _PickerFieldBox({
    required this.text,
    required this.isPlaceholder,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onTap,
  });

  final String text;
  final bool isPlaceholder;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 13.5,
                    color: isPlaceholder ? subtleText : null,
                    fontWeight:
                        isPlaceholder ? FontWeight.w400 : FontWeight.w600,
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
    );
  }
}

class _AttachmentRowCard extends StatelessWidget {
  const _AttachmentRowCard({
    required this.item,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
    required this.onRemove,
  });

  final SupportAttachmentItem item;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback? onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: item.hasError
                ? AppColors.error.withValues(alpha: 0.45)
                : borderColor,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: item.hasError
                    ? AppColors.error.withValues(alpha: 0.12)
                    : (isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4)),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                item.extensionLabel == 'PDF'
                    ? LucideIcons.fileText
                    : LucideIcons.image,
                size: 16,
                color: item.hasError ? AppColors.error : primaryColor,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    item.hasError ? item.errorMessage! : item.formattedSize,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: item.hasError ? AppColors.error : subtleText,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onRemove,
              icon: Icon(LucideIcons.trash2, size: 17, color: subtleText),
              tooltip: 'Remove attachment',
            ),
          ],
        ),
      ),
    );
  }
}

class _UpdatesAndPrivacyCards extends StatelessWidget {
  const _UpdatesAndPrivacyCards({
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onViewPrivacy,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onViewPrivacy;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(14),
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
                  Text(
                    'Support updates',
                    style: TextStyle(fontSize: 11.5, color: subtleText),
                  ),
                  const Spacer(),
                  const Text(
                    'In-app ticket updates',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'You can view responses and request updates in My Support Tickets.',
                style: TextStyle(fontSize: 11.5, color: subtleText),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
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
                  Icon(LucideIcons.shieldCheck, size: 16, color: primaryColor),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Protect your personal information',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Please do not include passwords, verification codes, payment card details or private medical information in your support request.',
                style:
                    TextStyle(fontSize: 11.5, color: subtleText, height: 1.4),
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: onViewPrivacy,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'View Privacy Policy',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: primaryColor,
                    ),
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

class _SensitiveReviewCheckbox extends StatelessWidget {
  const _SensitiveReviewCheckbox({
    required this.checked,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onChanged,
  });

  final bool checked;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => onChanged(!checked),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: checked ? primaryColor : borderColor,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: checked,
                onChanged: (v) => onChanged(v == true),
                activeColor: primaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'I have reviewed my request and removed unnecessary sensitive information.',
                style: TextStyle(fontSize: 12.5, height: 1.35),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
