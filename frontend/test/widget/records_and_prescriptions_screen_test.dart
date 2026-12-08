import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_medical_record_repository.dart';
import 'package:mediconnect/data/mock/mock_prescription_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/prescriptions/presentation/prescriptions_screen.dart';
import 'package:mediconnect/features/records/presentation/records_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('RecordsScreen filters by category and adds new record',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        medicalRecordRepositoryProvider.overrideWithValue(
          MockMedicalRecordRepository(store, delay: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const RecordsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('vitalsTrendCard')), findsOneWidget);
    expect(find.text('Comprehensive Lipid & Metabolic Panel'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Imaging'));
    await tester.pumpAndSettle();
    expect(find.text('Right Knee X-Ray (2 Views)'), findsOneWidget);
    expect(find.text('Comprehensive Lipid & Metabolic Panel'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'All'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('addRecordFab')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('addRecordTitleField')),
      'Vitamin D Lab Check',
    );
    await tester.enterText(
      find.byKey(const Key('addRecordProviderField')),
      'Dr. Marcus Chen',
    );
    await tester.enterText(
      find.byKey(const Key('addRecordSummaryField')),
      'Normal Vitamin D level at 42 ng/mL.',
    );

    final saveBtn = find.byKey(const Key('saveRecordButton'));
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();

    expect(find.text('Vitamin D Lab Check'), findsOneWidget);
  });

  testWidgets('PrescriptionsScreen requests refill and updates badge state',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          MockPrescriptionRepository(store, delay: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const PrescriptionsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 refills left'), findsOneWidget);
    await tester.tap(find.byKey(const Key('refillButton_rx-001')));
    await tester.pumpAndSettle();

    expect(find.text('1 refill left'), findsOneWidget);
    expect(find.text('Pending pharmacy'), findsOneWidget);
  });
}
