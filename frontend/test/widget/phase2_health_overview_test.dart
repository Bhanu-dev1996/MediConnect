import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/health_overview/presentation/health_overview_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'HealthOverviewScreen displays 6 metrics, switches chart range, and adds a Blood Pressure reading',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final tokenStorage = InMemoryTokenStorage();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        tokenStorageProvider.overrideWithValue(tokenStorage),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(
            store,
            delay: Duration.zero,
            tokenStorage: tokenStorage,
          ),
        ),
        discoveryRepositoryProvider.overrideWithValue(
          MockDiscoveryRepository(store, delay: Duration.zero),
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
          home: const HealthOverviewScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('6 of 6 metrics logged'), findsOneWidget);
    expect(find.text('Heart Rate Trend'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('metricTile_bloodPressure')));
    await tester.tap(find.byKey(const Key('metricTile_bloodPressure')));
    await tester.pumpAndSettle();
    expect(find.text('Blood Pressure Trend'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('rangeChip_7')));
    await tester.tap(find.byKey(const Key('rangeChip_7')));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days (mmHg)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('addHealthReadingButton')));
    await tester.pumpAndSettle();
    expect(find.text('Systolic (mmHg)'), findsOneWidget);
    expect(find.text('Diastolic (mmHg)'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('healthReadingPrimaryInput')),
      '124',
    );
    await tester.enterText(
      find.byKey(const Key('healthReadingSecondaryInput')),
      '80',
    );
    await tester.tap(find.byKey(const Key('saveHealthReadingButton')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.textContaining('124/80 mmHg'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('124/80 mmHg'), findsAtLeastNWidgets(1));
  });
}
