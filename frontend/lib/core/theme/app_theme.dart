import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppColors {
  AppColors._();

  // Brand & Core Palette
  static const Color primary = Color(0xFF087F72);
  static const Color secondary = Color(0xFF14B8A6);
  static const Color accent = Color(0xFFCCFBF1);
  static const Color primaryContainer = accent;

  // Light Surfaces & Text
  static const Color background = Color(0xFFF8FAFC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFE2E8F0);
  static const Color textPrimary = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF475569);

  // Dark Surfaces & Text
  static const Color darkBackground = Color(0xFF0B141A);
  static const Color darkSurface = Color(0xFF132029);
  static const Color darkSurfaceAlt = Color(0xFF1A2B36);
  static const Color darkBorder = Color(0xFF233644);
  static const Color darkTextPrimary = Color(0xFFF1F5F9);
  static const Color darkTextSecondary = Color(0xFF94A3B8);

  // Semantic Colors
  static const Color success = Color(0xFF22C55E);
  static const Color successText = Color(0xFF15803D);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color warning = Color(0xFFF59E0B);
  static const Color warningText = Color(0xFFB45309);
  static const Color warningBg = Color(0xFFFEF3C7);
  static const Color error = Color(0xFFEF4444);
  static const Color errorText = Color(0xFFB91C1C);
  static const Color errorBg = Color(0xFFFEE2E2);
  static const Color info = Color(0xFF0284C7);
  static const Color infoBg = Color(0xFFE0F2FE);
  static const Color consultationStage = Color(0xFF0F1E26);
}

final themeModeProvider = NotifierProvider<ThemeModeController, ThemeMode>(
  ThemeModeController.new,
);

class ThemeModeController extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.light;

  void setThemeMode(ThemeMode mode) {
    state = mode;
  }

  void toggleDarkMode(bool isDark) {
    state = isDark ? ThemeMode.dark : ThemeMode.light;
  }
}

enum AppTextScale {
  defaultScale(1.0, 'Default', '1.0x'),
  large(1.1, 'Large', '1.1x'),
  extraLarge(1.2, 'Extra Large', '1.2x');

  const AppTextScale(this.factor, this.label, this.badge);

  final double factor;
  final String label;
  final String badge;
}

class DisplayPreferences {
  const DisplayPreferences({
    this.textScale = AppTextScale.defaultScale,
    this.reduceMotion = false,
  });

  final AppTextScale textScale;
  final bool reduceMotion;

  DisplayPreferences copyWith({
    AppTextScale? textScale,
    bool? reduceMotion,
  }) {
    return DisplayPreferences(
      textScale: textScale ?? this.textScale,
      reduceMotion: reduceMotion ?? this.reduceMotion,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is DisplayPreferences &&
        other.textScale == textScale &&
        other.reduceMotion == reduceMotion;
  }

  @override
  int get hashCode => Object.hash(textScale, reduceMotion);
}

final displayPreferencesProvider =
    NotifierProvider<DisplayPreferencesController, DisplayPreferences>(
  DisplayPreferencesController.new,
);

class DisplayPreferencesController extends Notifier<DisplayPreferences> {
  static const String _textScaleKey = 'healora_text_scale';
  static const String _reduceMotionKey = 'healora_reduce_motion';

  @override
  DisplayPreferences build() => const DisplayPreferences();

  Future<void> loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final scaleName = prefs.getString(_textScaleKey);
      final scale = AppTextScale.values.firstWhere(
        (s) => s.name == scaleName,
        orElse: () => AppTextScale.defaultScale,
      );
      final reduceMotion = prefs.getBool(_reduceMotionKey) ?? false;
      state = DisplayPreferences(textScale: scale, reduceMotion: reduceMotion);
    } catch (_) {
      // Preserve defaults if local storage is unavailable.
    }
  }

  Future<void> savePreferences({
    required AppTextScale textScale,
    required bool reduceMotion,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_textScaleKey, textScale.name);
    await prefs.setBool(_reduceMotionKey, reduceMotion);
    state = DisplayPreferences(textScale: textScale, reduceMotion: reduceMotion);
  }
}

class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => _buildTheme(Brightness.light);
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);

  static ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkBackground : AppColors.background;
    final cardBg = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final activePrimary = isDark ? AppColors.secondary : AppColors.primary;

    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: activePrimary,
      onPrimary: isDark ? AppColors.darkBackground : Colors.white,
      primaryContainer:
          isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
      secondary: AppColors.secondary,
      surface: cardBg,
      error: AppColors.error,
      brightness: brightness,
    );

    final baseTextTheme = ThemeData(brightness: brightness).textTheme;
    final textTheme = GoogleFonts.plusJakartaSansTextTheme(baseTextTheme).apply(
      bodyColor: textPrimary,
      displayColor: textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: bg,
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: cardBg,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 1,
        centerTitle: false,
        titleTextStyle: textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: cardBg,
        elevation: isDark ? 0 : 2,
        shadowColor: Colors.black.withValues(alpha: 0.06),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: borderColor),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: cardBg,
        hintStyle: TextStyle(color: textSecondary),
        constraints: const BoxConstraints(minHeight: 56),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: borderColor),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: activePrimary, width: 1.5),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 56),
          textStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: activePrimary,
          minimumSize: const Size(48, 56),
          side: BorderSide(color: borderColor),
          textStyle: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(999),
        ),
      ),
      switchTheme: SwitchThemeData(
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        trackOutlineWidth: const WidgetStatePropertyAll(1.2),
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return isDark ? AppColors.darkBackground : Colors.white;
          }
          return isDark ? AppColors.darkTextSecondary : const Color(0xFF64748B);
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return activePrimary;
          }
          return isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return borderColor;
        }),
      ),
    );
  }
}
