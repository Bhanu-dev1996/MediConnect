import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_appointment_repository.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/mock_payment_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/appointments/presentation/appointments_screen.dart';
import 'package:mediconnect/features/appointments/presentation/book_appointment_screen.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('validates booking reason and navigates to Appointments on confirm',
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
      initialLocation: '/book',
      routes: [
        GoRoute(
          path: '/book',
          builder: (_, _) => const BookAppointmentScreen(doctorId: 'doc-001'),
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

    final confirmBtn = find.byKey(const Key('confirmBookingButton'));
    await tester.ensureVisible(confirmBtn);
    await tester.tap(confirmBtn);
    await tester.pump();
    expect(find.text('Please enter at least 5 characters'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('bookingReasonField')),
      'Annual preventive cardiology follow-up',
    );
    await tester.ensureVisible(confirmBtn);
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(find.text('Appointments'), findsOneWidget);
    expect(
      find.text('Reason: Annual preventive cardiology follow-up'),
      findsOneWidget,
    );
  });
}
