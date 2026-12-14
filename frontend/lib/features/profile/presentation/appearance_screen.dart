import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/appearance_sheets.dart';

/// Appearance & Theme settings screen with live dashboard preview,
/// Light/Dark/System selection, Text Size scaling, and Reduce Motion toggle.
class AppearanceScreen extends ConsumerStatefulWidget {
  const AppearanceScreen({super.key});

  @override
  ConsumerState<AppearanceScreen> createState() => _AppearanceScreenState();
}

class _AppearanceScreenState extends ConsumerState<AppearanceScreen> {
  late ThemeMode _initialThemeMode;
  late ThemeMode _draftThemeMode;
  late DisplayPreferences _initialDisplay;
  late DisplayPreferences _draftDisplay;

  bool _isSaving = false;
  String? _saveError;
  bool _allowPopOnce = false;

  bool get _isDirty =>
      _draftThemeMode != _initialThemeMode ||
      _draftDisplay != _initialDisplay;

  @override
  void initState() {
    super.initState();
    _initialThemeMode = ref.read(themeModeProvider);
    _draftThemeMode = _initialThemeMode;
    _initialDisplay = ref.read(displayPreferencesProvider);
    _draftDisplay = _initialDisplay;
  }

  Future<void> _handleReset() async {
    final confirmed = await showResetAppearanceSheet(context);
    if (!confirmed || !mounted) return;
    setState(() {
      _draftThemeMode = ThemeMode.system;
      _draftDisplay = const DisplayPreferences(
        textScale: AppTextScale.defaultScale,
        reduceMotion: false,
      );
      _saveError = null;
    });
  }

  Future<void> _handleCancelOrBack() async {
    if (_isSaving) return;
    if (_isDirty) {
      final discard = await showDiscardAppearanceChangesSheet(context);
      if (!discard || !mounted) return;
    }
    _allowPopOnce = true;
    if (mounted) Navigator.of(context).pop(false);
  }

  Future<void> _applyAppearance() async {
    if (_isSaving || !_isDirty) return;
    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      ref.read(themeModeProvider.notifier).setThemeMode(_draftThemeMode);
      await ref.read(displayPreferencesProvider.notifier).savePreferences(
            textScale: _draftDisplay.textScale,
            reduceMotion: _draftDisplay.reduceMotion,
          );

      if (!const bool.fromEnvironment('USE_MOCK_DATA', defaultValue: false)) {
        try {
          final modeStr = switch (_draftThemeMode) {
            ThemeMode.light => 'light',
            ThemeMode.dark => 'dark',
            ThemeMode.system => 'system',
          };
          final scaleStr = switch (_draftDisplay.textScale) {
            AppTextScale.defaultScale => 'default',
            AppTextScale.large => 'large',
            AppTextScale.extraLarge => 'larger',
          };
          await ref
              .read(apiClientProvider)
              .dio
              .patch<Map<String, dynamic>>(
            '/preferences',
            data: {
              'theme_mode': modeStr,
              'text_scale': scaleStr,
              'reduce_motion': _draftDisplay.reduceMotion,
            },
          );
        } catch (_) {
          // Local appearance change succeeds even if remote sync is offline.
        }
      }

      if (!mounted) return;
      setState(() {
        _initialThemeMode = _draftThemeMode;
        _initialDisplay = _draftDisplay;
        _isSaving = false;
      });
      _allowPopOnce = true;
      Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveError =
            'Unable to save your appearance settings. Please try again.';
      });
    }
  }

  String _themeName(ThemeMode mode) => switch (mode) {
        ThemeMode.light => 'Light',
        ThemeMode.dark => 'Dark',
        ThemeMode.system => 'System',
      };

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final firstName =
        (patient != null && patient.firstName.trim().isNotEmpty)
            ? patient.firstName.trim()
            : 'Alex';

    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final previewDark = switch (_draftThemeMode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system => platformBrightness == Brightness.dark,
    };

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isTablet = screenWidth >= 760;

    return PopScope(
      canPop: _allowPopOnce || !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        await _handleCancelOrBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: isTablet
              ? _buildTabletBody(
                  context: context,
                  firstName: firstName,
                  previewDark: previewDark,
                  platformBrightness: platformBrightness,
                  isDark: isDark,
                  borderColor: borderColor,
                  surfaceColor: surfaceColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  textTheme: textTheme,
                )
              : _buildMobileBody(
                  context: context,
                  firstName: firstName,
                  previewDark: previewDark,
                  platformBrightness: platformBrightness,
                  screenWidth: screenWidth,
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
    required String firstName,
    required bool previewDark,
    required Brightness platformBrightness,
    required double screenWidth,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final compactThemeStack = screenWidth < 360 ||
        MediaQuery.textScalerOf(context).scale(1.0) > 1.25;

    return Column(
      children: [
        _AppearanceTopBar(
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isDark ? LucideIcons.moon : LucideIcons.sun,
                      size: 20,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Make yourself comfortable.',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.3,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Customize how Healora looks and feels, wherever you are.',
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
                _PersistenceErrorCard(
                  message: _saveError!,
                  themeLabel: _themeName(_draftThemeMode),
                  textSizeLabel:
                      '${_draftDisplay.textScale.label} (${_draftDisplay.textScale.badge})',
                  reduceMotionOn: _draftDisplay.reduceMotion,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onRetry: _applyAppearance,
                ),
                const SizedBox(height: 16),
              ],
              _LivePreviewSection(
                firstName: firstName,
                previewDark: previewDark,
                textScaleFactor: _draftDisplay.textScale.factor,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
              ),
              const SizedBox(height: 20),
              _ThemeChoiceSection(
                selectedMode: _draftThemeMode,
                platformBrightness: platformBrightness,
                compactStack: compactThemeStack,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                onSelect: (mode) => setState(() => _draftThemeMode = mode),
              ),
              const SizedBox(height: 20),
              _DisplayPreferencesSection(
                displayPrefs: _draftDisplay,
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                textTheme: textTheme,
                onScaleChanged: (scale) => setState(
                  () => _draftDisplay =
                      _draftDisplay.copyWith(textScale: scale),
                ),
                onReduceMotionChanged: (value) => setState(
                  () => _draftDisplay =
                      _draftDisplay.copyWith(reduceMotion: value),
                ),
              ),
              const SizedBox(height: 18),
              _DesignedAroundYouCard(
                isDark: isDark,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
            ],
          ),
        ),
        _AppearanceBottomBar(
          isDirty: _isDirty,
          isSaving: _isSaving,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          onApply: _applyAppearance,
          onCancel: _handleCancelOrBack,
        ),
      ],
    );
  }

  Widget _buildTabletBody({
    required BuildContext context,
    required String firstName,
    required bool previewDark,
    required Brightness platformBrightness,
    required bool isDark,
    required Color borderColor,
    required Color surfaceColor,
    required Color primaryColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final canApply = _isDirty && !_isSaving;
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
                      'Appearance',
                      style: textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Customize how Healora looks and feels, wherever you are.',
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
                key: const Key('appearanceApplyButton'),
                onPressed: canApply ? _applyAppearance : null,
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
                label: Text(
                  _isSaving ? 'Applying...' : 'Apply Appearance',
                ),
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
                  _PersistenceErrorCard(
                    message: _saveError!,
                    themeLabel: _themeName(_draftThemeMode),
                    textSizeLabel:
                        '${_draftDisplay.textScale.label} (${_draftDisplay.textScale.badge})',
                    reduceMotionOn: _draftDisplay.reduceMotion,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    onRetry: _applyAppearance,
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
                          _LivePreviewSection(
                            firstName: firstName,
                            previewDark: previewDark,
                            textScaleFactor: _draftDisplay.textScale.factor,
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                          ),
                          const SizedBox(height: 16),
                          _DesignedAroundYouCard(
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
                          _ThemeChoiceSection(
                            selectedMode: _draftThemeMode,
                            platformBrightness: platformBrightness,
                            compactStack: false,
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            textTheme: textTheme,
                            onSelect: (mode) =>
                                setState(() => _draftThemeMode = mode),
                          ),
                          const SizedBox(height: 20),
                          _DisplayPreferencesSection(
                            displayPrefs: _draftDisplay,
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            textTheme: textTheme,
                            onScaleChanged: (scale) => setState(
                              () => _draftDisplay =
                                  _draftDisplay.copyWith(textScale: scale),
                            ),
                            onReduceMotionChanged: (value) => setState(
                              () => _draftDisplay =
                                  _draftDisplay.copyWith(reduceMotion: value),
                            ),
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
      ],
    );
  }
}

class _AppearanceTopBar extends StatelessWidget {
  const _AppearanceTopBar({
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
                    'Appearance',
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
              key: const Key('appearanceResetButton'),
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
        key: const Key('appearanceBackButton'),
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

class _LivePreviewSection extends StatelessWidget {
  const _LivePreviewSection({
    required this.firstName,
    required this.previewDark,
    required this.textScaleFactor,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
  });

  final String firstName;
  final bool previewDark;
  final double textScaleFactor;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;

  @override
  Widget build(BuildContext context) {
    final pvBg = previewDark ? const Color(0xFF0B141A) : const Color(0xFFF8FAFC);
    final pvSurface =
        previewDark ? const Color(0xFF132029) : const Color(0xFFFFFFFF);
    final pvBorder =
        previewDark ? const Color(0xFF233644) : const Color(0xFFE2E8F0);
    final pvTextPrimary =
        previewDark ? const Color(0xFFF1F5F9) : const Color(0xFF0F172A);
    final pvTextSub =
        previewDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final pvAccent = previewDark ? AppColors.secondary : AppColors.primary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Live Preview',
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
                previewDark ? 'Dark Theme' : 'Light Theme',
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
        AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: pvBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: pvBorder, width: 1.5),
          ),
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScaleFactor),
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
                            'Good morning, $firstName',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: pvTextPrimary,
                            ),
                          ),
                          Text(
                            'Healthcare, closer to you.',
                            style: TextStyle(fontSize: 10, color: pvTextSub),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: pvSurface,
                        shape: BoxShape.circle,
                        border: Border.all(color: pvBorder),
                      ),
                      child: Icon(LucideIcons.bell, size: 12, color: pvTextSub),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: pvSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: pvBorder),
                  ),
                  child: Row(
                    children: [
                      Icon(LucideIcons.search, size: 12, color: pvTextSub),
                      const SizedBox(width: 6),
                      Text(
                        'Search doctors, specialties...',
                        style: TextStyle(fontSize: 10.5, color: pvTextSub),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: previewDark
                          ? const [Color(0xFF0A6B60), Color(0xFF064841)]
                          : const [Color(0xFF087F72), Color(0xFF066359)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Find trusted care nearby',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Book in-person or video visits.',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 9.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Book Now',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: pvSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: pvBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Upcoming Appointment',
                              style: TextStyle(fontSize: 10, color: pvTextSub),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: previewDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFE6F7F4),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Confirmed',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: pvAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: previewDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFE6F7F4),
                            child: Text(
                              'MP',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: pvAccent,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Dr. Maya Patel',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: pvTextPrimary,
                                  ),
                                ),
                                Text(
                                  'General Medicine · 10:30 AM',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    color: pvTextSub,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: pvAccent,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'Details',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    for (final tab in const [
                      (LucideIcons.calendarCheck, 'Home', true),
                      (LucideIcons.search, 'Doctors', false),
                      (LucideIcons.fileText, 'Visits', false),
                      (LucideIcons.monitor, 'Profile', false),
                    ])
                      Column(
                        children: [
                          Icon(
                            tab.$1,
                            size: 13,
                            color: tab.$3 ? pvAccent : pvTextSub,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tab.$2,
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight:
                                  tab.$3 ? FontWeight.w700 : FontWeight.w500,
                              color: tab.$3 ? pvAccent : pvTextSub,
                            ),
                          ),
                        ],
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

class _ThemeChoiceSection extends StatelessWidget {
  const _ThemeChoiceSection({
    required this.selectedMode,
    required this.platformBrightness,
    required this.compactStack,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onSelect,
  });

  final ThemeMode selectedMode;
  final Brightness platformBrightness;
  final bool compactStack;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final ValueChanged<ThemeMode> onSelect;

  @override
  Widget build(BuildContext context) {
    final options = [
      (
        mode: ThemeMode.light,
        key: const Key('appearanceThemeOption_light'),
        title: 'Light',
        subtitle: 'Bright and clean.',
      ),
      (
        mode: ThemeMode.dark,
        key: const Key('appearanceThemeOption_dark'),
        title: 'Dark',
        subtitle: 'Calm and comfortable.',
      ),
      (
        mode: ThemeMode.system,
        key: const Key('appearanceThemeOption_system'),
        title: 'System',
        subtitle: 'Match your device.',
      ),
    ];

    final deviceAppearanceLabel =
        platformBrightness == Brightness.dark ? 'Dark' : 'Light';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Choose your theme',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Select the appearance that works best for you.',
          style: TextStyle(fontSize: 12, color: subtleText),
        ),
        const SizedBox(height: 12),
        if (compactStack)
          Column(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                _ThemeStackCard(
                  itemKey: options[i].key,
                  mode: options[i].mode,
                  title: options[i].title,
                  subtitle: options[i].subtitle,
                  selected: selectedMode == options[i].mode,
                  isDark: isDark,
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  primaryColor: primaryColor,
                  subtleText: subtleText,
                  onTap: () => onSelect(options[i].mode),
                ),
                if (i != options.length - 1) const SizedBox(height: 8),
              ],
            ],
          )
        else
          Row(
            children: [
              for (var i = 0; i < options.length; i++) ...[
                Expanded(
                  child: _ThemeGridCard(
                    itemKey: options[i].key,
                    mode: options[i].mode,
                    title: options[i].title,
                    subtitle: options[i].subtitle,
                    selected: selectedMode == options[i].mode,
                    isDark: isDark,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    primaryColor: primaryColor,
                    subtleText: subtleText,
                    onTap: () => onSelect(options[i].mode),
                  ),
                ),
                if (i != options.length - 1) const SizedBox(width: 10),
              ],
            ],
          ),
        if (selectedMode == ThemeMode.system) ...[
          const SizedBox(height: 12),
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
                Row(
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
                        LucideIcons.smartphone,
                        size: 17,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Automatically adapts to your device.',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            "Healora follows your device's light or dark appearance settings.",
                            style: TextStyle(
                              fontSize: 12,
                              color: subtleText,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isDark
                        ? AppColors.darkSurfaceAlt
                        : const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Current device appearance:',
                          style: TextStyle(fontSize: 11.5, color: subtleText),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3E3A)
                              : const Color(0xFFCCFBF1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          deviceAppearanceLabel,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: primaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Updates automatically when your device theme changes, without requiring an app restart.',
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
      ],
    );
  }
}

class _ThemeGridCard extends StatelessWidget {
  const _ThemeGridCard({
    required this.itemKey,
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
  });

  final Key itemKey;
  final ThemeMode mode;
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: itemKey,
      color: selected
          ? (isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4))
          : surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: selected ? primaryColor : borderColor,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ThemeMiniSwatch(mode: mode, borderColor: borderColor),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    size: 16,
                    color: selected ? primaryColor : borderColor,
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                style: TextStyle(fontSize: 11, color: subtleText, height: 1.25),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeStackCard extends StatelessWidget {
  const _ThemeStackCard({
    required this.itemKey,
    required this.mode,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
  });

  final Key itemKey;
  final ThemeMode mode;
  final String title;
  final String subtitle;
  final bool selected;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final icon = switch (mode) {
      ThemeMode.light => LucideIcons.sun,
      ThemeMode.dark => LucideIcons.moon,
      ThemeMode.system => LucideIcons.smartphone,
    };

    return Material(
      key: itemKey,
      color: selected
          ? (isDark ? const Color(0xFF0E3330) : const Color(0xFFE6F7F4))
          : surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? primaryColor : borderColor,
          width: selected ? 1.6 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 18, color: selected ? primaryColor : subtleText),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: subtleText),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 18,
                color: selected ? primaryColor : borderColor,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeMiniSwatch extends StatelessWidget {
  const _ThemeMiniSwatch({
    required this.mode,
    required this.borderColor,
  });

  final ThemeMode mode;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    Widget half({required bool dark}) => Container(
          padding: const EdgeInsets.all(6),
          color: dark ? const Color(0xFF0B141A) : Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                height: 8,
                width: 24,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              const SizedBox(height: 5),
              Container(
                height: 5,
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xFF233644)
                      : const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ],
          ),
        );

    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor),
        ),
        child: switch (mode) {
          ThemeMode.light => half(dark: false),
          ThemeMode.dark => half(dark: true),
          ThemeMode.system => Row(
              children: [
                Expanded(child: half(dark: false)),
                Expanded(child: half(dark: true)),
              ],
            ),
        },
      ),
    );
  }
}

class _DisplayPreferencesSection extends StatelessWidget {
  const _DisplayPreferencesSection({
    required this.displayPrefs,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.textTheme,
    required this.onScaleChanged,
    required this.onReduceMotionChanged,
  });

  final DisplayPreferences displayPrefs;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final TextTheme textTheme;
  final ValueChanged<AppTextScale> onScaleChanged;
  final ValueChanged<bool> onReduceMotionChanged;

  @override
  Widget build(BuildContext context) {
    final scale = displayPrefs.textScale;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Display Preferences',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.type,
                      size: 18,
                      color: primaryColor,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Text Size',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Adjust the readability of Healora.',
                          style: TextStyle(fontSize: 12, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    scale.badge,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  for (var i = 0; i < AppTextScale.values.length; i++) ...[
                    Expanded(
                      child: Builder(
                        builder: (context) {
                          final opt = AppTextScale.values[i];
                          final active = scale == opt;
                          return InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () => onScaleChanged(opt),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 9),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: active
                                    ? (isDark
                                        ? const Color(0xFF0E3E3A)
                                        : const Color(0xFFCCFBF1))
                                    : (isDark
                                        ? AppColors.darkSurfaceAlt
                                        : const Color(0xFFF1F5F9)),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: active ? primaryColor : borderColor,
                                ),
                              ),
                              child: Text(
                                opt.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? primaryColor : subtleText,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (i != AppTextScale.values.length - 1)
                      const SizedBox(width: 8),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Sample preview (${scale.label} · ${scale.badge})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: subtleText,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your health, your way.',
                      style: TextStyle(
                        fontSize: 14 * scale.factor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Book appointments, manage your records and stay connected with your healthcare journey.',
                      style: TextStyle(
                        fontSize: 12 * scale.factor,
                        color: subtleText,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: displayPrefs.reduceMotion
                          ? (isDark
                              ? const Color(0xFF0E3330)
                              : const Color(0xFFE6F7F4))
                          : (isDark
                              ? AppColors.darkSurfaceAlt
                              : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      LucideIcons.zapOff,
                      size: 18,
                      color: displayPrefs.reduceMotion
                          ? primaryColor
                          : subtleText,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Reduce Motion',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Minimize animations and visual transitions.',
                          style: TextStyle(fontSize: 12, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                  AppSwitch(
                    value: displayPrefs.reduceMotion,
                    onChanged: onReduceMotionChanged,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: displayPrefs.reduceMotion
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Active motion adjustments',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '• Simplified screen transitions and entrance effects\n'
                            '• Decorative looping and parallax animations disabled\n'
                            '• Essential loading indicators preserved',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: subtleText,
                              height: 1.4,
                            ),
                          ),
                        ],
                      )
                    : Text(
                        "Healora always respects your device's system reduced-motion setting, even when this toggle is off.",
                        style: TextStyle(
                          fontSize: 11.5,
                          color: subtleText,
                          height: 1.35,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DesignedAroundYouCard extends StatelessWidget {
  const _DesignedAroundYouCard({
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: primaryColor.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  LucideIcons.accessibility,
                  size: 17,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Designed around you.',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Healora adapts to supported device accessibility settings for a more comfortable experience.',
                      style: TextStyle(
                        fontSize: 12,
                        color: subtleText,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.accessibility, size: 14, color: primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Supports dynamic text scaling, screen readers, and system reduced motion.',
                    style: TextStyle(fontSize: 11.5, color: subtleText),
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

class _PersistenceErrorCard extends StatelessWidget {
  const _PersistenceErrorCard({
    required this.message,
    required this.themeLabel,
    required this.textSizeLabel,
    required this.reduceMotionOn,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onRetry,
  });

  final String message;
  final String themeLabel;
  final String textSizeLabel;
  final bool reduceMotionOn;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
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
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(LucideIcons.rotateCcw, size: 14),
                label: const Text('Retry'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.error,
                  side: BorderSide(
                    color: AppColors.error.withValues(alpha: 0.45),
                  ),
                  minimumSize: const Size(0, 34),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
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
              const Text(
                'Your Draft Selection',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              _DraftSummaryRow(
                label: 'Theme',
                value: themeLabel,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 4),
              _DraftSummaryRow(
                label: 'Text Size',
                value: textSizeLabel,
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
              const SizedBox(height: 4),
              _DraftSummaryRow(
                label: 'Reduce Motion',
                value: reduceMotionOn ? 'On' : 'Off',
                primaryColor: primaryColor,
                subtleText: subtleText,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DraftSummaryRow extends StatelessWidget {
  const _DraftSummaryRow({
    required this.label,
    required this.value,
    required this.primaryColor,
    required this.subtleText,
  });

  final String label;
  final String value;
  final Color primaryColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(fontSize: 12, color: subtleText)),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: primaryColor,
          ),
        ),
      ],
    );
  }
}

class _AppearanceBottomBar extends StatelessWidget {
  const _AppearanceBottomBar({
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
            key: const Key('appearanceApplyButton'),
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
              isSaving ? 'Applying Appearance...' : 'Apply Appearance',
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
