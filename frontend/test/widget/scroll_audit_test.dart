import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_appointment_repository.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_consultation_repository.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/mock_medical_record_repository.dart';
import 'package:mediconnect/data/mock/mock_medication_repository.dart';
import 'package:mediconnect/data/mock/mock_notification_repository.dart';
import 'package:mediconnect/data/mock/mock_payment_repository.dart';
import 'package:mediconnect/data/mock/mock_prescription_repository.dart';
import 'package:mediconnect/data/mock/mock_support_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/appointments/presentation/appointments_screen.dart';
import 'package:mediconnect/features/appointments/presentation/book_appointment_screen.dart';
import 'package:mediconnect/features/articles/presentation/article_detail_screen.dart';
import 'package:mediconnect/features/articles/presentation/articles_screen.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/auth/presentation/complete_profile_screen.dart';
import 'package:mediconnect/features/auth/presentation/forgot_password_screen.dart';
import 'package:mediconnect/features/auth/presentation/onboarding_screen.dart';
import 'package:mediconnect/features/auth/presentation/register_screen.dart';
import 'package:mediconnect/features/auth/presentation/reset_password_screen.dart';
import 'package:mediconnect/features/auth/presentation/reset_success_screen.dart';
import 'package:mediconnect/features/auth/presentation/sign_in_screen.dart';
import 'package:mediconnect/features/auth/presentation/verify_email_screen.dart';
import 'package:mediconnect/features/auth/presentation/welcome_screen.dart';
import 'package:mediconnect/features/consultation/presentation/consultation_screen.dart';
import 'package:mediconnect/features/doctors/presentation/doctor_detail_screen.dart';
import 'package:mediconnect/features/doctors/presentation/doctor_discovery_screen.dart';
import 'package:mediconnect/features/facilities/presentation/facilities_screen.dart';
import 'package:mediconnect/features/facilities/presentation/facility_detail_screen.dart';
import 'package:mediconnect/features/health_overview/presentation/health_overview_screen.dart';
import 'package:mediconnect/features/home/presentation/home_screen.dart';
import 'package:mediconnect/features/legal/presentation/legal_screens.dart';
import 'package:mediconnect/features/medications/presentation/medications_screen.dart';
import 'package:mediconnect/features/notifications/presentation/notifications_screen.dart';
import 'package:mediconnect/features/payments/presentation/payments_screen.dart';
import 'package:mediconnect/features/prescriptions/presentation/prescriptions_screen.dart';
import 'package:mediconnect/features/profile/presentation/profile_screen.dart';
import 'package:mediconnect/features/quick_actions/presentation/quick_actions_screen.dart';
import 'package:mediconnect/features/records/presentation/record_detail_screen.dart';
import 'package:mediconnect/features/records/presentation/records_screen.dart';
import 'package:mediconnect/features/search/presentation/global_search_screen.dart';
import 'package:mediconnect/features/search/presentation/search_results_screen.dart';
import 'package:mediconnect/features/specialties/presentation/specialties_screen.dart';
import 'package:mediconnect/features/support/presentation/support_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> verifyScrollToLast({
    required WidgetTester tester,
    required String label,
    required Widget screen,
    required Finder lastFinder,
    bool loggedIn = true,
  }) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final store = MockDataStore.seeded();
    final tokenStorage = InMemoryTokenStorage();
    final authRepo = MockAuthRepository(
      store,
      delay: Duration.zero,
      tokenStorage: tokenStorage,
    );
    if (loggedIn) {
      await authRepo.signInAsDemo();
    }

    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        tokenStorageProvider.overrideWithValue(tokenStorage),
        authRepositoryProvider.overrideWithValue(authRepo),
        doctorRepositoryProvider.overrideWithValue(
          MockDoctorRepository(store, delay: Duration.zero),
        ),
        appointmentRepositoryProvider.overrideWithValue(
          MockAppointmentRepository(store, delay: Duration.zero),
        ),
        medicalRecordRepositoryProvider.overrideWithValue(
          MockMedicalRecordRepository(store, delay: Duration.zero),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          MockPrescriptionsCompatRepository(store),
        ),
        consultationRepositoryProvider.overrideWithValue(
          MockConsultationRepository(store, delay: Duration.zero),
        ),
        discoveryRepositoryProvider.overrideWithValue(
          MockDiscoveryRepository(store, delay: Duration.zero),
        ),
        notificationRepositoryProvider.overrideWithValue(
          MockNotificationRepository(store, delay: Duration.zero),
        ),
        medicationRepositoryProvider.overrideWithValue(
          MockMedicationRepository(store, delay: Duration.zero),
        ),
        paymentRepositoryProvider.overrideWithValue(
          MockPaymentRepository(store, delay: Duration.zero),
        ),
        supportRepositoryProvider.overrideWithValue(
          MockSupportRepository(store, delay: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    if (loggedIn) {
      await container.read(authControllerProvider.future);
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(390, 844),
              padding: EdgeInsets.only(top: 44, bottom: 28),
              viewPadding: EdgeInsets.only(top: 44, bottom: 28),
            ),
            child: screen,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpAndSettle();

    final verticalScrollables = find.byWidgetPredicate(
      (w) =>
          w is Scrollable &&
          (w.axisDirection == AxisDirection.down ||
              w.axisDirection == AxisDirection.up),
    );

    if (verticalScrollables.evaluate().isNotEmpty) {
      final state = tester.state<ScrollableState>(verticalScrollables.first);
      for (var i = 0; i < 6; i++) {
        final target = state.position.maxScrollExtent;
        if ((state.position.pixels - target).abs() < 0.5 && i > 0) break;
        state.position.jumpTo(target);
        await tester.pumpAndSettle();
      }
    }

    expect(
      lastFinder,
      findsOneWidget,
      reason: '$label did not reveal bottom item ($lastFinder) at maxScrollExtent',
    );

    final rect = tester.getRect(lastFinder.first);
    expect(
      rect.bottom <= 844 - 28 + 0.5,
      isTrue,
      reason:
          '$label bottom item (${rect.bottom.toStringAsFixed(1)}) clipped or under gesture bar (> 816.0)',
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    container.dispose();
  }

  testWidgets('Audit every screen scrollability and bottom inset clearance',
      (tester) async {
    final cases = <(String, Widget, Finder, bool)>[
      (
        'HomeScreen',
        const HomeScreen(),
        find.textContaining('Simulated portfolio wellness'),
        true,
      ),
      (
        'DoctorDiscoveryScreen',
        const DoctorDiscoveryScreen(),
        find.text('Dr. Mateo Alvarez'),
        true,
      ),
      (
        'DoctorDetailScreen',
        const DoctorDetailScreen(doctorId: 'doc-001'),
        find.textContaining('Patient Reviews'),
        true,
      ),
      (
        'BookAppointmentFlowOverview',
        const BookAppointmentScreen(),
        find.byKey(const Key('bookingStep1ContinueButton')),
        true,
      ),
      (
        'BookAppointmentScreen',
        const BookAppointmentScreen(doctorId: 'doc-001'),
        find.byKey(const Key('bookingStep3ContinueButton')),
        true,
      ),
      (
        'AppointmentsScreen',
        const AppointmentsScreen(),
        find.textContaining('Dr. Samuel Okafor'),
        true,
      ),
      (
        'RecordsScreen',
        const RecordsScreen(),
        find.textContaining('Right Knee X-Ray'),
        true,
      ),
      (
        'RecordDetailScreen',
        const RecordDetailScreen(recordId: 'rec-001'),
        find.textContaining('Mock attachment metadata'),
        true,
      ),
      (
        'PrescriptionsScreen',
        const PrescriptionsScreen(),
        find.textContaining('Cetirizine'),
        true,
      ),
      (
        'MedicationsScreen',
        const MedicationsScreen(),
        find.byKey(const Key('medTakenButton_med-003')),
        true,
      ),
      (
        'ProfileScreen',
        const ProfileScreen(),
        find.byKey(const Key('profileLogOutButton')),
        true,
      ),
      (
        'PaymentsScreen',
        const PaymentsScreen(),
        find.text('Annual Wellness Video Visit'),
        true,
      ),
      (
        'SupportScreen',
        const SupportScreen(),
        find.byKey(const Key('submitSupportButton')),
        true,
      ),
      (
        'FacilitiesScreen',
        const FacilitiesScreen(),
        find.text('ActiveMotion Physiotherapy'),
        true,
      ),
      (
        'FacilityDetailScreen',
        const FacilityDetailScreen(facilityId: 'fac-001'),
        find.text('Emergency Care Notice'),
        true,
      ),
      (
        'SpecialtiesScreen',
        const SpecialtiesScreen(),
        find.text('Browse All Doctors'),
        true,
      ),
      (
        'HealthOverviewScreen',
        const HealthOverviewScreen(),
        find.textContaining('Self-reported').last,
        true,
      ),
      (
        'QuickActionsScreen',
        const QuickActionsScreen(),
        find.text('New to Healora?'),
        true,
      ),
      (
        'ArticlesScreen',
        const ArticlesScreen(),
        find.textContaining('Preparing Questions Before Your Annual Checkup'),
        true,
      ),
      (
        'ArticleDetailScreen',
        const ArticleDetailScreen(articleId: 'art-001'),
        find.text('Related Articles'),
        true,
      ),
      (
        'NotificationsScreen',
        const NotificationsScreen(),
        find.text('Consultation Summary Ready'),
        true,
      ),
      (
        'GlobalSearchScreen',
        const GlobalSearchScreen(),
        find.text('Health tips & guides'),
        true,
      ),
      (
        'SearchResultsScreen',
        const SearchResultsScreen(initialQuery: ''),
        find.text('Health Articles (6)'),
        true,
      ),
      (
        'TermsScreen',
        const TermsScreen(),
        find.textContaining('Contact & Support'),
        true,
      ),
      (
        'PrivacyScreen',
        const PrivacyScreen(),
        find.textContaining('Contact & Privacy Support'),
        true,
      ),
      (
        'WelcomeScreen',
        const WelcomeScreen(),
        find.byKey(const Key('welcomeSignInButton')),
        false,
      ),
      (
        'SignInScreen',
        const SignInScreen(),
        find.byKey(const Key('demoSignInButton')),
        false,
      ),
      (
        'RegisterScreen',
        const RegisterScreen(),
        find.byKey(const Key('registerSubmitButton')),
        false,
      ),
      (
        'CompleteProfileScreen',
        const CompleteProfileScreen(),
        find.byKey(const Key('completeProfileSkipBottomButton')),
        true,
      ),
      (
        'OnboardingScreen',
        const OnboardingScreen(),
        find.byKey(const Key('onboardingNextButton')),
        false,
      ),
      (
        'ForgotPasswordScreen',
        const ForgotPasswordScreen(),
        find.byKey(const Key('resetActionButton')),
        false,
      ),
      (
        'ResetPasswordScreen',
        const ResetPasswordScreen(),
        find.byKey(const Key('requestNewResetLinkButton')),
        false,
      ),
      (
        'ResetSuccessScreen',
        const ResetSuccessScreen(),
        find.byKey(const Key('backToLoginButton')),
        false,
      ),
      (
        'VerifyEmailScreen',
        const VerifyEmailScreen(email: 'alex.morgan@mediconnect.demo'),
        find.byKey(const Key('changeEmailButton')),
        false,
      ),
      (
        'ConsultationScreen',
        const ConsultationScreen(appointmentId: 'appt-001'),
        find.byKey(const Key('consultationChatInput')),
        true,
      ),
    ];

    final failures = <String>[];
    for (final (label, screen, lastFinder, loggedIn) in cases) {
      try {
        await verifyScrollToLast(
          tester: tester,
          label: label,
          screen: screen,
          lastFinder: lastFinder,
          loggedIn: loggedIn,
        );
      } catch (e) {
        failures.add('$label -> $e');
      }
    }

    expect(failures, isEmpty, reason: failures.join('\n\n'));
  });

  testWidgets('OnboardingScreen scrolls cleanly on compact landscape viewports',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(640, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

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
          home: const OnboardingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('onboardingNextButton')), findsOneWidget);
  });
}

class MockPrescriptionsCompatRepository extends MockPrescriptionRepository {
  MockPrescriptionsCompatRepository(super.store)
      : super(delay: Duration.zero);
}
