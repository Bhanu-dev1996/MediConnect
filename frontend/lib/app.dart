import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/router/app_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/error_state_view.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/auth/presentation/splash_screen.dart';

/// Minimum duration the branded splash screen stays visible on cold start.
final splashDurationProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 1400),
);

class MediConnectApp extends ConsumerStatefulWidget {
  const MediConnectApp({super.key});

  @override
  ConsumerState<MediConnectApp> createState() => _MediConnectAppState();
}

class _MediConnectAppState extends ConsumerState<MediConnectApp> {
  Timer? _splashTimer;
  late bool _splashElapsed;

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(displayPreferencesProvider.notifier).loadFromPrefs(),
    );
    final duration = ref.read(splashDurationProvider);
    if (duration <= Duration.zero) {
      _splashElapsed = true;
    } else {
      _splashElapsed = false;
      _splashTimer = Timer(duration, () {
        if (mounted) {
          setState(() => _splashElapsed = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _splashTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);
    final authAsync = ref.watch(authControllerProvider);
    final onboardingAsync = ref.watch(onboardingControllerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final displayPrefs = ref.watch(displayPreferencesProvider);

    if (!_splashElapsed ||
        (authAsync.isLoading && !authAsync.hasValue) ||
        (onboardingAsync.isLoading && !onboardingAsync.hasValue)) {
      return MaterialApp(
        title: 'Healora',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        home: const SplashScreen(),
      );
    }

    if (authAsync.hasError || onboardingAsync.hasError) {
      final errorText = (authAsync.error ?? onboardingAsync.error).toString();
      return MaterialApp(
        title: 'Healora',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: themeMode,
        home: Scaffold(
          body: ErrorStateView(
            message: 'Unable to initialize services: $errorText',
            onRetry: () {
              ref.invalidate(authControllerProvider);
              ref.invalidate(onboardingControllerProvider);
            },
          ),
        ),
      );
    }

    return MaterialApp.router(
      title: 'Healora',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final baseScale = mq.textScaler.scale(1.0);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(
              baseScale * displayPrefs.textScale.factor,
            ),
            disableAnimations: displayPrefs.reduceMotion || mq.disableAnimations,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
