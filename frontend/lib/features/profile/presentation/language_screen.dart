import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/language_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AppLanguageOption {
  const _AppLanguageOption({
    required this.id,
    required this.code,
    required this.nativeLabel,
    required this.englishLabel,
    required this.heroSubtitle,
    required this.previewGreeting,
    required this.previewSearchHint,
    required this.previewBookAction,
    required this.previewRecordsAction,
    required this.previewUpcomingTitle,
    required this.previewViewAll,
  });

  final String id;
  final String code;
  final String nativeLabel;
  final String englishLabel;
  final String heroSubtitle;
  final String previewGreeting;
  final String previewSearchHint;
  final String previewBookAction;
  final String previewRecordsAction;
  final String previewUpcomingTitle;
  final String previewViewAll;
}

/// Dedicated Language selection screen with live localized preview,
/// System Default detection, search, and upcoming regional language list.
class LanguageScreen extends ConsumerStatefulWidget {
  const LanguageScreen({super.key});

  @override
  ConsumerState<LanguageScreen> createState() => _LanguageScreenState();
}

class _LanguageScreenState extends ConsumerState<LanguageScreen> {
  static const String _langPrefKey = 'healora_app_language';
  static const String _systemId = 'System Default';

  static const List<_AppLanguageOption> _availableLanguages = [
    _AppLanguageOption(
      id: 'English',
      code: 'EN',
      nativeLabel: 'English',
      englishLabel: 'English',
      heroSubtitle: 'English (India)',
      previewGreeting: 'Welcome back,',
      previewSearchHint: 'Find a doctor...',
      previewBookAction: 'Book an appointment.',
      previewRecordsAction: 'Medical records',
      previewUpcomingTitle: 'Upcoming appointments.',
      previewViewAll: 'View all',
    ),
    _AppLanguageOption(
      id: 'Telugu',
      code: 'TE',
      nativeLabel: 'తెలుగు',
      englishLabel: 'Telugu',
      heroSubtitle: 'Telugu',
      previewGreeting: 'మళ్ళీ స్వాగతం,',
      previewSearchHint: 'డాక్టర్‌ను వెతకండి...',
      previewBookAction: 'అపాయింట్‌మెంట్ బుక్ చేయండి',
      previewRecordsAction: 'వైద్య రికార్డులు',
      previewUpcomingTitle: 'రాబోయే అపాయింట్‌మెంట్లు',
      previewViewAll: 'అన్నీ చూడండి',
    ),
    _AppLanguageOption(
      id: 'Hindi',
      code: 'HI',
      nativeLabel: 'हिन्दी',
      englishLabel: 'Hindi',
      heroSubtitle: 'Hindi',
      previewGreeting: 'फिर से स्वागत है,',
      previewSearchHint: 'डॉक्टर खोजें...',
      previewBookAction: 'अपॉइंटमेंट बुक करें',
      previewRecordsAction: 'मेडिकल रिकॉर्ड',
      previewUpcomingTitle: 'आगामी अपॉइंटमेंट',
      previewViewAll: 'सभी देखें',
    ),
  ];

  static const List<({String native, String english})> _comingSoonLanguages = [
    (native: 'தமிழ்', english: 'Tamil'),
    (native: 'ಕನ್ನಡ', english: 'Kannada'),
    (native: 'മലയാളം', english: 'Malayalam'),
    (native: 'मराठी', english: 'Marathi'),
    (native: 'বাংলা', english: 'Bengali'),
    (native: 'ગુજરાતી', english: 'Gujarati'),
  ];

  final TextEditingController _searchController = TextEditingController();

  String _initialSelection = 'English';
  String _draftSelection = 'English';
  bool _moreExpanded = false;
  bool _isLoading = true;
  bool _isSaving = false;
  String? _saveError;
  bool _allowPopOnce = false;

  bool get _isDirty => _draftSelection != _initialSelection;

  @override
  void initState() {
    super.initState();
    _loadLanguage();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      var saved = prefs.getString(_langPrefKey) ?? 'English';
      if (!kUseMockData) {
        try {
          final remote =
              await ref.read(phase3ApiServiceProvider).fetchPreferences();
          final code = remote['language_code'] as String?;
          final mapped = switch (code) {
            'te' => 'Telugu',
            'hi' => 'Hindi',
            'system' => _systemId,
            'en' => 'English',
            _ => null,
          };
          if (mapped != null) {
            saved = mapped;
            await prefs.setString(_langPrefKey, saved);
          }
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _initialSelection = saved;
        _draftSelection = saved;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  String _deviceLanguageCode() {
    final locale = ui.PlatformDispatcher.instance.locale;
    return locale.languageCode.toLowerCase();
  }

  String _deviceLanguageDisplayName() {
    return switch (_deviceLanguageCode()) {
      'en' => 'English',
      'te' => 'Telugu',
      'hi' => 'Hindi',
      'ta' => 'Tamil',
      'kn' => 'Kannada',
      'ml' => 'Malayalam',
      'mr' => 'Marathi',
      'bn' => 'Bengali',
      'gu' => 'Gujarati',
      final code => code.toUpperCase(),
    };
  }

  bool _isDeviceLanguageSupported() {
    final code = _deviceLanguageCode();
    return code == 'en' || code == 'te' || code == 'hi';
  }

  _AppLanguageOption _resolveEffectiveOption(String selection) {
    if (selection == _systemId) {
      final code = _deviceLanguageCode();
      return switch (code) {
        'te' => _availableLanguages[1],
        'hi' => _availableLanguages[2],
        _ => _availableLanguages[0],
      };
    }
    return _availableLanguages.firstWhere(
      (lang) => lang.id == selection || lang.englishLabel == selection,
      orElse: () => _availableLanguages[0],
    );
  }

  Future<void> _handleReset() async {
    final confirmed = await showResetLanguageSheet(context);
    if (!confirmed || !mounted) return;
    setState(() {
      _draftSelection = _systemId;
      _saveError = null;
    });
  }

  Future<void> _handleCancelOrBack() async {
    if (_isSaving) return;
    if (_isDirty) {
      final discard = await showDiscardLanguageChangesSheet(context);
      if (!discard || !mounted) return;
    }
    _allowPopOnce = true;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _applyLanguage() async {
    if (_isSaving || !_isDirty) return;
    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_langPrefKey, _draftSelection);
      if (!kUseMockData) {
        final code = switch (_draftSelection) {
          'Telugu' => 'te',
          'Hindi' => 'hi',
          _systemId => 'system',
          _ => 'en',
        };
        try {
          await ref
              .read(phase3ApiServiceProvider)
              .updatePreferences({'language_code': code});
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _initialSelection = _draftSelection;
        _isSaving = false;
      });
      _allowPopOnce = true;
      Navigator.of(context).pop(_draftSelection);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError =
            'Unable to save your language preference. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final userName =
        (patient != null && patient.fullName.trim().isNotEmpty)
            ? patient.fullName.trim()
            : 'Alex Morgan';

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;

    final query = _searchController.text.trim().toLowerCase();
    final isSearching = query.isNotEmpty;
    final filteredLanguages = isSearching
        ? _availableLanguages.where((lang) {
            final haystack =
                '${lang.englishLabel} ${lang.nativeLabel} ${lang.code}'
                    .toLowerCase();
            return haystack.contains(query);
          }).toList()
        : _availableLanguages;
    final showSystemCard = !isSearching ||
        'system default device language'
            .contains(query);

    final appliedOption = _resolveEffectiveOption(_initialSelection);
    final previewOption = _resolveEffectiveOption(_draftSelection);

    return PopScope(
      canPop: _allowPopOnce || !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleCancelOrBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : isTablet
                  ? _buildTabletBody(
                      context: context,
                      userName: userName,
                      appliedOption: appliedOption,
                      previewOption: previewOption,
                      filteredLanguages: filteredLanguages,
                      showSystemCard: showSystemCard,
                      isSearching: isSearching,
                      isDark: isDark,
                      borderColor: borderColor,
                      surfaceColor: surfaceColor,
                      primaryColor: primaryColor,
                      subtleText: subtleText,
                      textTheme: textTheme,
                    )
                  : _buildMobileBody(
                      context: context,
                      userName: userName,
                      appliedOption: appliedOption,
                      previewOption: previewOption,
                      filteredLanguages: filteredLanguages,
                      showSystemCard: showSystemCard,
                      isSearching: isSearching,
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

  Widget _buildMobileBody({
    required BuildContext context,
    required String userName,
    required _AppLanguageOption appliedOption,
    required _AppLanguageOption previewOption,
    required List<_AppLanguageOption> filteredLanguages,
    required bool showSystemCard,
    required bool isSearching,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final noResults = isSearching && filteredLanguages.isEmpty && !showSystemCard;

    return Column(
      children: [
        _LanguageTopBar(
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
              if (!isSearching) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3330)
                            : const Color(0xFFE6F7F4),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.globe,
                        size: 19,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Healthcare in your language.',
                            style: textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Choose the language that makes your healthcare experience more comfortable.',
                            style: textTheme.bodySmall?.copyWith(
                              color: subtleText,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_saveError != null) ...[
                  _LanguageSaveErrorBanner(
                    message: _saveError!,
                    isDark: isDark,
                    onRetry: _applyLanguage,
                  ),
                  const SizedBox(height: 14),
                ],
                _CurrentLanguageHeroCard(
                  appliedOption: appliedOption,
                  isSystemDefault: _initialSelection == _systemId,
                  isDark: isDark,
                ),
                const SizedBox(height: 14),
              ],
              _LanguageSearchField(
                controller: _searchController,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                onChanged: (_) => setState(() {}),
                onClear: () {
                  _searchController.clear();
                  setState(() {});
                },
              ),
              const SizedBox(height: 18),
              if (noResults)
                _EmptyLanguageSearchCard(
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onClear: () {
                    _searchController.clear();
                    setState(() {});
                  },
                )
              else ...[
                if (showSystemCard) ...[
                  _DeviceLanguageSection(
                    selected: _draftSelection == _systemId,
                    deviceLanguageLabel: _deviceLanguageDisplayName(),
                    isSupported: _isDeviceLanguageSupported(),
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                    onTap: () => setState(() => _draftSelection = _systemId),
                  ),
                  const SizedBox(height: 18),
                ],
                if (filteredLanguages.isNotEmpty) ...[
                  _AvailableLanguagesSection(
                    languages: filteredLanguages,
                    draftSelection: _draftSelection,
                    initialSelection: _initialSelection,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                    onSelect: (id) => setState(() => _draftSelection = id),
                  ),
                  const SizedBox(height: 18),
                ],
                if (!isSearching) ...[
                  _LanguagePreviewSection(
                    option: previewOption,
                    userName: userName,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                  ),
                  const SizedBox(height: 18),
                  _MoreLanguagesCard(
                    expanded: _moreExpanded,
                    languages: _comingSoonLanguages,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    subtleText: subtleText,
                    onToggle: () =>
                        setState(() => _moreExpanded = !_moreExpanded),
                  ),
                  const SizedBox(height: 16),
                  _LanguageExperienceCard(
                    isDark: isDark,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                  ),
                ],
              ],
            ],
          ),
        ),
        _LanguageBottomBar(
          isDirty: _isDirty,
          isSaving: _isSaving,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onApply: _applyLanguage,
          onCancel: _handleCancelOrBack,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required BuildContext context,
    required String userName,
    required _AppLanguageOption appliedOption,
    required _AppLanguageOption previewOption,
    required List<_AppLanguageOption> filteredLanguages,
    required bool showSystemCard,
    required bool isSearching,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final canApply = _isDirty && !_isSaving;
    final noResults = isSearching && filteredLanguages.isEmpty && !showSystemCard;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 10),
          child: Row(
            children: [
              _BackSquareButton(
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                onTap: _handleCancelOrBack,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Language',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Healthcare in your language.',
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
                key: const Key('languageApplyButton'),
                onPressed: canApply ? _applyLanguage : null,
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
                label: Text(_isSaving ? 'Applying...' : 'Apply Language'),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: borderColor),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_saveError != null) ...[
                  _LanguageSaveErrorBanner(
                    message: _saveError!,
                    isDark: isDark,
                    onRetry: _applyLanguage,
                  ),
                  const SizedBox(height: 18),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 320,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _CurrentLanguageHeroCard(
                            appliedOption: appliedOption,
                            isSystemDefault: _initialSelection == _systemId,
                            isDark: isDark,
                          ),
                          const SizedBox(height: 16),
                          _LanguagePreviewSection(
                            option: previewOption,
                            userName: userName,
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                          ),
                          const SizedBox(height: 16),
                          _LanguageExperienceCard(
                            isDark: isDark,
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
                        children: [
                          _LanguageSearchField(
                            controller: _searchController,
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            onChanged: (_) => setState(() {}),
                            onClear: () {
                              _searchController.clear();
                              setState(() {});
                            },
                          ),
                          const SizedBox(height: 18),
                          if (noResults)
                            _EmptyLanguageSearchCard(
                              isDark: isDark,
                              surfaceColor: surfaceColor,
                              borderColor: borderColor,
                              primaryColor: primaryColor,
                              subtleText: subtleText,
                              onClear: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          else ...[
                            if (showSystemCard) ...[
                              _DeviceLanguageSection(
                                selected: _draftSelection == _systemId,
                                deviceLanguageLabel:
                                    _deviceLanguageDisplayName(),
                                isSupported: _isDeviceLanguageSupported(),
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                                textTheme: textTheme,
                                onTap: () =>
                                    setState(() => _draftSelection = _systemId),
                              ),
                              const SizedBox(height: 18),
                            ],
                            if (filteredLanguages.isNotEmpty) ...[
                              _AvailableLanguagesSection(
                                languages: filteredLanguages,
                                draftSelection: _draftSelection,
                                initialSelection: _initialSelection,
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                primaryColor: primaryColor,
                                subtleText: subtleText,
                                textTheme: textTheme,
                                onSelect: (id) =>
                                    setState(() => _draftSelection = id),
                              ),
                              const SizedBox(height: 18),
                            ],
                            if (!isSearching)
                              _MoreLanguagesCard(
                                expanded: _moreExpanded,
                                languages: _comingSoonLanguages,
                                isDark: isDark,
                                surfaceColor: surfaceColor,
                                borderColor: borderColor,
                                subtleText: subtleText,
                                onToggle: () => setState(
                                  () => _moreExpanded = !_moreExpanded,
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _LanguageTopBar extends StatelessWidget {
  const _LanguageTopBar({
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
            _BackSquareButton(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Language',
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
              key: const Key('languageResetButton'),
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

class _BackSquareButton extends StatelessWidget {
  const _BackSquareButton({
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
  });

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
        key: const Key('languageBackButton'),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: const SizedBox(
          width: 40,
          height: 40,
          child: Icon(Icons.arrow_back_rounded, size: 20),
        ),
      ),
    );
  }
}

class _CurrentLanguageHeroCard extends StatelessWidget {
  const _CurrentLanguageHeroCard({
    required this.appliedOption,
    required this.isSystemDefault,
    required this.isDark,
  });

  final _AppLanguageOption appliedOption;
  final bool isSystemDefault;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(LucideIcons.globe, size: 15, color: Colors.white70),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'CURRENT LANGUAGE',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Text(
                  'Applied',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            appliedOption.nativeLabel,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isSystemDefault
                ? '${appliedOption.heroSubtitle} · System Default'
                : appliedOption.heroSubtitle,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Your Healora experience, in your preferred language.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageSearchField extends StatelessWidget {
  const _LanguageSearchField({
    required this.controller,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final active = controller.text.trim().isNotEmpty;
    return TextField(
      key: const Key('languageSearchField'),
      controller: controller,
      onChanged: onChanged,
      decoration: InputDecoration(
        hintText: 'Search languages',
        filled: true,
        fillColor: surfaceColor,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        prefixIcon: Icon(
          LucideIcons.search,
          size: 18,
          color: active
              ? primaryColor
              : Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                onPressed: onClear,
              )
            : null,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: active ? primaryColor : borderColor,
            width: active ? 1.5 : 1,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: primaryColor, width: 1.6),
        ),
      ),
    );
  }
}

class _DeviceLanguageSection extends StatelessWidget {
  const _DeviceLanguageSection({
    required this.selected,
    required this.deviceLanguageLabel,
    required this.isSupported,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onTap,
  });

  final bool selected;
  final String deviceLanguageLabel;
  final bool isSupported;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Device Language',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Material(
          key: const Key('languageOption_system'),
          color: selected
              ? (isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4))
              : surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(
              color: selected ? primaryColor : borderColor,
              width: selected ? 1.5 : 1,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(
                      LucideIcons.smartphone,
                      size: 18,
                      color: selected ? primaryColor : subtleText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'System Default',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Match your device language\nDevice language: $deviceLanguageLabel${!isSupported ? ' · Using English fallback' : ''}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: subtleText,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 20,
                    color: selected ? primaryColor : borderColor,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (!isSupported) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.languages, size: 17, color: primaryColor),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Using English as your default.',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Your device language is not currently supported by Healora. Healora will use English because $deviceLanguageLabel is not currently supported.',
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
          ),
        ],
      ],
    );
  }
}

class _AvailableLanguagesSection extends StatelessWidget {
  const _AvailableLanguagesSection({
    required this.languages,
    required this.draftSelection,
    required this.initialSelection,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onSelect,
  });

  final List<_AppLanguageOption> languages;
  final String draftSelection;
  final String initialSelection;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Available Languages',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Select your preferred application language.',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < languages.length; i++) ...[
          Builder(
            builder: (context) {
              final lang = languages[i];
              final selected = draftSelection == lang.id;
              final currentlyApplied = initialSelection == lang.id;
              return Material(
                key: Key('languageOption_${lang.id}'),
                color: selected
                    ? (isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6F7F4))
                    : surfaceColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: selected ? primaryColor : borderColor,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => onSelect(lang.id),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: selected
                                ? primaryColor
                                : (isDark
                                    ? AppColors.darkSurfaceAlt
                                    : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Text(
                            lang.code,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : subtleText,
                            ),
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
                                      lang.nativeLabel,
                                      style: const TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (currentlyApplied) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: isDark
                                            ? AppColors.darkSurfaceAlt
                                            : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        'Currently Applied',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                          color: subtleText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                lang.englishLabel,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          selected
                              ? Icons.check_circle_rounded
                              : Icons.radio_button_unchecked_rounded,
                          size: 20,
                          color: selected ? primaryColor : borderColor,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          if (i != languages.length - 1) const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _LanguagePreviewSection extends StatelessWidget {
  const _LanguagePreviewSection({
    required this.option,
    required this.userName,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
  });

  final _AppLanguageOption option;
  final String userName;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Language Preview',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3E3A)
                    : const Color(0xFFE6F7F4),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                option.nativeLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: primaryColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          option.previewGreeting,
                          style: TextStyle(fontSize: 11, color: subtleText),
                        ),
                        Text(
                          userName,
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'healora.',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.search, size: 13, color: subtleText),
                    const SizedBox(width: 6),
                    Text(
                      option.previewSearchHint,
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.calendarCheck,
                            size: 14,
                            color: Colors.white,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              option.previewBookAction,
                              maxLines: 2,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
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
                          Icon(
                            LucideIcons.fileText,
                            size: 14,
                            color: primaryColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              option.previewRecordsAction,
                              maxLines: 2,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      option.previewUpcomingTitle,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      option.previewViewAll,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MoreLanguagesCard extends StatelessWidget {
  const _MoreLanguagesCard({
    required this.expanded,
    required this.languages,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onToggle,
  });

  final bool expanded;
  final List<({String native, String english})> languages;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onToggle;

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
        children: [
          InkWell(
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              child: Row(
                children: [
                  const Text(
                    'More Languages',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkSurfaceAlt
                          : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      'Coming Soon',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: subtleText,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: borderColor),
            for (var i = 0; i < languages.length; i++) ...[
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${languages[i].english} · ${languages[i].native}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    Text(
                      'Coming Soon',
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                  ],
                ),
              ),
              if (i != languages.length - 1)
                Divider(height: 1, color: borderColor),
            ],
          ],
        ],
      ),
    );
  }
}

class _LanguageExperienceCard extends StatelessWidget {
  const _LanguageExperienceCard({
    required this.isDark,
    required this.primaryColor,
    required this.subtleText,
  });

  final bool isDark;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E2C29) : const Color(0xFFE6F7F4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF194B46) : const Color(0xFFB8EAE2),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.info, size: 17, color: primaryColor),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your language, your experience.',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Changing your language updates supported application menus, buttons, messages and navigation.',
                  style: TextStyle(
                    fontSize: 12,
                    color: subtleText,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Doctor names, uploaded medical documents and original medical records remain in their original language.',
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
    );
  }
}

class _EmptyLanguageSearchCard extends StatelessWidget {
  const _EmptyLanguageSearchCard({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onClear,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.searchX, size: 22, color: primaryColor),
          ),
          const SizedBox(height: 14),
          const Text(
            'No languages found.',
            style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Try searching using a different language name.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: subtleText),
          ),
          const SizedBox(height: 16),
          FilledButton.tonal(
            onPressed: onClear,
            child: const Text('Clear Search'),
          ),
        ],
      ),
    );
  }
}

class _LanguageSaveErrorBanner extends StatelessWidget {
  const _LanguageSaveErrorBanner({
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
          FilledButton(
            onPressed: onRetry,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.error,
              minimumSize: const Size(0, 34),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _LanguageBottomBar extends StatelessWidget {
  const _LanguageBottomBar({
    required this.isDirty,
    required this.isSaving,
    required this.surfaceColor,
    required this.borderColor,
    required this.onApply,
    required this.onCancel,
  });

  final bool isDirty;
  final bool isSaving;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onApply;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final canApply = isDirty && !isSaving;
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
            key: const Key('languageApplyButton'),
            onPressed: canApply ? onApply : null,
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
              isSaving ? 'Applying language...' : 'Apply Language',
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
