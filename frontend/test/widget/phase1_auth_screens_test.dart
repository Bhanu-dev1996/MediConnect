import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/auth/presentation/complete_profile_screen.dart';
import 'package:mediconnect/features/auth/presentation/forgot_password_screen.dart';
import 'package:mediconnect/features/auth/presentation/register_screen.dart';
import 'package:mediconnect/features/auth/presentation/reset_password_screen.dart';
import 'package:mediconnect/features/auth/presentation/reset_success_screen.dart';
import 'package:mediconnect/features/auth/presentation/verify_email_screen.dart';
import 'package:mediconnect/features/legal/presentation/legal_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'RegisterScreen shows dynamic password strength and validates confirm/terms',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const RegisterScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('registerPasswordField')),
      'StrongPass1!',
    );
    await tester.pump();
    expect(find.text('Strong password'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('registerNameField')),
      'Taylor Reed',
    );
    await tester.enterText(
      find.byKey(const Key('registerEmailField')),
      'taylor@example.com',
    );
    await tester.enterText(
      find.byKey(const Key('registerConfirmPasswordField')),
      'DifferentPass1!',
    );

    final submitBtn = find.byKey(const Key('registerSubmitButton'));
    await tester.scrollUntilVisible(
      submitBtn,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(submitBtn);
    await tester.pump();
    expect(find.text('Passwords do not match.'), findsOneWidget);
  });

  testWidgets('VerifyEmailScreen starts 60s resend cooldown', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const VerifyEmailScreen(email: 'taylor@example.com'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final resendBtn = find.byKey(const Key('resendVerificationButton'));
    await tester.ensureVisible(resendBtn);
    await tester.pumpAndSettle();
    await tester.tap(resendBtn);
    await tester.pump();
    expect(find.text('Resend email in 60s'), findsOneWidget);
    expect(find.text('A new verification email has been sent.'), findsOneWidget);

    final verifyBtn = find.byKey(const Key('verifyOtpButton'));
    await tester.ensureVisible(verifyBtn);
    await tester.pumpAndSettle();
    await tester.tap(verifyBtn);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(find.text('Email verified!'), findsOneWidget);
    expect(find.text('Continue to Complete Profile'), findsOneWidget);

    // Unmount so cooldown timer cancels cleanly before test binding verifies.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('ResetSuccessScreen, TermsScreen, and PrivacyScreen render cleanly',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const ResetSuccessScreen(),
      ),
    );
    expect(find.textContaining('Password reset'), findsOneWidget);
    expect(find.text('Password updated'), findsOneWidget);
    expect(find.text('Back to Login'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const TermsScreen(),
      ),
    );
    expect(find.text('Terms & Conditions'), findsAtLeastNWidgets(1));
    expect(find.textContaining('Portfolio & Demo Disclaimer'), findsOneWidget);
    expect(find.text('Jump to section'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const PrivacyScreen(),
      ),
    );
    expect(find.text('Privacy Policy'), findsAtLeastNWidgets(1));
    expect(find.text('Privacy at a Glance'), findsOneWidget);
    expect(find.text('Demo Data Handling'), findsOneWidget);
  });

  testWidgets(
      'ForgotPasswordScreen validates email, transitions to Check your email, and handles resend cooldown',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ForgotPasswordScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Forgot your password?'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('resetEmailField')),
      'invalid-email',
    );
    final sendBtn = find.byKey(const Key('resetActionButton'));
    await tester.ensureVisible(sendBtn);
    await tester.tap(sendBtn);
    await tester.pump();
    expect(find.text('Please enter a valid email address.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('resetEmailField')),
      'maya.chen@healora.health',
    );
    await tester.pump();
    await tester.ensureVisible(sendBtn);
    await tester.tap(sendBtn);
    await tester.pumpAndSettle();

    expect(find.text('Check your email'), findsOneWidget);
    expect(find.text('maya.chen@healora.health'), findsOneWidget);
    expect(find.text('Open Email App'), findsOneWidget);
    expect(find.text('Back to Login'), findsOneWidget);

    final resendBtn = find.byKey(const Key('resendResetLinkButton'));
    await tester.ensureVisible(resendBtn);
    await tester.tap(resendBtn);
    await tester.pump();
    expect(find.text('Resend reset link in 60s'), findsOneWidget);
    expect(
      find.text('Reset link sent. Check your inbox and spam folder.'),
      findsOneWidget,
    );

    final changeEmailBtn = find.byKey(const Key('changeResetEmailButton'));
    await tester.ensureVisible(changeEmailBtn);
    await tester.tap(changeEmailBtn);
    await tester.pumpAndSettle();
    expect(find.text('Forgot your password?'), findsOneWidget);

    // Unmount so cooldown timer cancels cleanly before test binding verifies.
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
      'ResetPasswordScreen handles expired session, password strength, and match state',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final repo = MockAuthRepository(store, delay: Duration.zero);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const ResetPasswordScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Reset link expired'), findsOneWidget);
    expect(find.text('Request New Reset Link'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await repo.requestPasswordReset('alex@example.com');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const ResetPasswordScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('newPasswordField')), 'abc');
    await tester.pump();
    expect(find.text('Weak password'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('newPasswordField')),
      'StrongPass1!',
    );
    await tester.pump();
    expect(find.text('Strong password'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('confirmNewPasswordField')),
      'Mismatch1!',
    );
    await tester.pump();
    expect(find.text('Passwords do not match'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('confirmNewPasswordField')),
      'StrongPass1!',
    );
    await tester.pump();
    expect(find.text('Passwords match'), findsOneWidget);
  });

  testWidgets(
      'CompleteProfileScreen renders single-page Figma layout without stepper and supports pickers',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const CompleteProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Complete your'), findsOneWidget);
    expect(find.byType(Stepper), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    expect(find.byKey(const Key('completeProfileSkipTopButton')), findsOneWidget);
    expect(find.byKey(const Key('completeProfileCountryCodeBadge')), findsOneWidget);
    expect(find.text('+91'), findsOneWidget);
    await tester.tap(find.byKey(const Key('completeProfileCountryCodeBadge')));
    await tester.pumpAndSettle();
    expect(find.text('Select country code'), findsNothing);

    await tester.tap(find.byKey(const Key('completeProfileGenderField')));
    await tester.pumpAndSettle();
    expect(find.text('Select gender'), findsNothing);
    await tester.tap(find.text('Female').last);
    await tester.pumpAndSettle();
    expect(find.text('Female'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.byKey(const Key('completeProfileBloodGroupField')),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('completeProfileBloodGroupField')));
    await tester.pumpAndSettle();
    expect(find.text('Select blood group'), findsNothing);
    await tester.tap(find.text('AB+').last);
    await tester.pumpAndSettle();
    expect(find.text('AB+'), findsOneWidget);
  });
}
