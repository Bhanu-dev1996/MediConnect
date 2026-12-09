import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_appointment_repository.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/mock_payment_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/appointments/presentation/appointments_screen.dart';
import 'package:mediconnect/features/appointments/presentation/book_appointment_screen.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'walks through Quick Actions 9-step Figma booking flow with validation, confirmation, and details',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        doctorRepositoryProvider.overrideWithValue(
          MockDoctorRepository(store, delay: Duration.zero),
        ),
        discoveryRepositoryProvider.overrideWithValue(
          MockDiscoveryRepository(store, delay: Duration.zero),
        ),
        appointmentRepositoryProvider.overrideWithValue(
          MockAppointmentRepository(store, delay: Duration.zero),
        ),
        paymentRepositoryProvider.overrideWithValue(
          MockPaymentRepository(store, delay: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();

    final router = GoRouter(
      initialLocation: '/book-appointment',
      routes: [
        GoRoute(
          path: '/book-appointment',
          builder: (_, _) => const BookAppointmentScreen(),
        ),
        GoRoute(
          path: '/appointments',
          builder: (_, _) => const AppointmentsScreen(),
        ),
      ],
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Step 1: Book Appointment overview
    expect(find.text('Step 1 of 7'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingStep1ContinueButton')));
    await tester.pumpAndSettle();

    // Step 2: Select Doctor
    expect(find.text('Step 2 of 7'), findsOneWidget);
    expect(find.byKey(const Key('bookingStep2SearchField')), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingStep2ContinueButton')));
    await tester.pumpAndSettle();

    // Step 3: Consultation Type
    expect(find.text('Step 3 of 7'), findsOneWidget);
    expect(find.text('Choose how you want to meet'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingStep3ContinueButton')));
    await tester.pumpAndSettle();

    // Step 4: Select Date & Time
    expect(find.text('Step 4 of 7'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingStep4ContinueButton')));
    await tester.pumpAndSettle();

    // Step 5: Patient Information (validation guard then continue)
    expect(find.text('Step 5 of 7'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingStep5ContinueButton')));
    await tester.pump();
    expect(find.text('Please enter at least 5 characters'), findsOneWidget);
    expect(
      find.text('Please complete the highlighted required fields before continuing.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('bookingReasonField')),
      'Annual preventive cardiology follow-up',
    );
    await tester.tap(find.byKey(const Key('bookingStep5ContinueButton')));
    await tester.pumpAndSettle();

    // Step 6: Review Appointment
    expect(find.text('Step 6 of 7'), findsOneWidget);
    expect(find.text('Payment Summary (Simulated)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingStep6ContinueButton')));
    await tester.pumpAndSettle();

    // Step 7: Simulated Payment
    expect(find.text('Step 7 of 7'), findsOneWidget);
    expect(find.text('Portfolio Simulation Only'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirmBookingButton')));
    await tester.pumpAndSettle();

    // Screen 8: Appointment confirmed!
    expect(find.text('Appointment confirmed!'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingViewAppointmentButton')));
    await tester.pumpAndSettle();

    // Screen 9: Appointment Details + Cancel sheet
    expect(find.text('Appointment Details'), findsOneWidget);
    expect(find.text('Confirmed (Demo)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bookingDetailsCancelButton')));
    await tester.pumpAndSettle();
    expect(find.text('Cancel appointment?'), findsOneWidget);
  });
}
