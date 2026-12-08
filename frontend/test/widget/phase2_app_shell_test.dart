import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/app.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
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
      'AppShell renders NavigationRail on wide tablet viewport and preserves tabs',
      (tester) async {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    final store = MockDataStore.seeded();
    final tokenStorage = InMemoryTokenStorage();
    final authRepo = MockAuthRepository(
      store,
      delay: Duration.zero,
      tokenStorage: tokenStorage,
    );
    await authRepo.signInAsDemo();

    tester.view.physicalSize = const Size(1024, 768);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(Duration.zero),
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
            MockPrescriptionRepository(store, delay: Duration.zero),
          ),
          consultationRepositoryProvider.overrideWithValue(
            MockConsultationRepository(store, delay: Duration.zero),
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
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
        ],
        child: const MediConnectApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tabletNavRail')), findsOneWidget);
    expect(find.byKey(const Key('bottomNavBar')), findsNothing);
    expect(find.text('Alex Morgan'), findsOneWidget);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('tabletNavRail')),
        matching: find.text('Doctors'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Find a Doctor'), findsOneWidget);
  });
}
