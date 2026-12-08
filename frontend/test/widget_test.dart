import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/app.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'MediConnectApp flows from Onboarding to SignInScreen and Home on demo login',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(Duration.zero),
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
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
            MockPrescriptionRepository(store, delay: Duration.zero),
          ),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
          medicationRepositoryProvider.overrideWithValue(
            MockMedicationRepository(store, delay: Duration.zero),
          ),
          notificationRepositoryProvider.overrideWithValue(
            MockNotificationRepository(store, delay: Duration.zero),
          ),
          paymentRepositoryProvider.overrideWithValue(
            MockPaymentRepository(store, delay: Duration.zero),
          ),
          supportRepositoryProvider.overrideWithValue(
            MockSupportRepository(store, delay: Duration.zero),
          ),
          consultationRepositoryProvider.overrideWithValue(
            MockConsultationRepository(
              store,
              delay: Duration.zero,
              replyDelay: Duration.zero,
            ),
          ),
        ],
        child: const MediConnectApp(),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Find the right doctor for you.', findRichText: true),
        findsOneWidget);

    await tester.tap(find.byKey(const Key('onboardingNextButton')));
    await tester.pumpAndSettle();
    expect(
      find.text('Your appointment,\nyour schedule.', findRichText: true),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('onboardingNextButton')));
    await tester.pumpAndSettle();
    expect(
      find.text('Your health, all\nin one place.', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Get Started'), findsOneWidget);

    await tester.tap(find.byKey(const Key('onboardingNextButton')));
    await tester.pumpAndSettle();
    expect(
      find.text('Your health journey\nstarts here.', findRichText: true),
      findsOneWidget,
    );

    final welcomeSignInBtn = find.byKey(const Key('welcomeSignInButton'));
    await tester.ensureVisible(welcomeSignInBtn);
    await tester.pumpAndSettle();
    await tester.tap(welcomeSignInBtn);
    await tester.pumpAndSettle();
    expect(find.text('Welcome back!'), findsOneWidget);

    final demoBtn = find.byKey(const Key('demoSignInButton'));
    await tester.ensureVisible(demoBtn);
    await tester.pumpAndSettle();
    await tester.tap(demoBtn);
    await tester.pumpAndSettle();

    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.byKey(const Key('homeGreetingText')), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Upcoming Appointment'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Upcoming Appointment'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Recommended Doctors'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recommended Doctors'), findsOneWidget);

    final bottomNav = find.byKey(const Key('bottomNavBar'));
    expect(find.descendant(of: bottomNav, matching: find.text('Home')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Doctors')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Bookings')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Records')), findsOneWidget);
    expect(find.descendant(of: bottomNav, matching: find.text('Profile')), findsOneWidget);

    await tester.tap(find.descendant(of: bottomNav, matching: find.text('Profile')));
    await tester.pumpAndSettle();
    expect(find.text('Profile & Settings'), findsOneWidget);
  });
}
