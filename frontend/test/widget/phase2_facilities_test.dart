import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/facilities/presentation/facilities_screen.dart';
import 'package:mediconnect/features/facilities/presentation/facility_detail_screen.dart';

void main() {
  testWidgets(
      'FacilitiesScreen renders location banner, filters by search and category, and simulates permission denied',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const FacilitiesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nearby Facilities'), findsOneWidget);
    expect(find.text('Austin, TX (Simulated distances)'), findsOneWidget);
    expect(find.text('Healora Medical Centre'), findsWidgets);

    await tester.tap(find.byKey(const Key('changeLocationButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Seattle, WA (Simulated)'));
    await tester.pumpAndSettle();
    expect(find.text('Seattle, WA (Simulated distances)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('changeLocationButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simulate Location Permission Denied'));
    await tester.pumpAndSettle();
    expect(find.text('Location permission not granted'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('facilitiesSearchField')),
      'Nova',
    );
    await tester.pumpAndSettle();
    expect(find.text('Facilities (1)'), findsOneWidget);
    expect(find.text('Nova Diagnostics'), findsOneWidget);
  });

  testWidgets(
      'FacilityDetailScreen displays demo facility metadata, services, and doctors',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
          doctorRepositoryProvider.overrideWithValue(
            MockDoctorRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const FacilityDetailScreen(facilityId: 'fac-001'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Healora Medical Centre'), findsOneWidget);
    expect(find.text('Simulated Demo Facility'), findsOneWidget);

    await tester.tap(find.byKey(const Key('facilitySaveButton')));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('410 Medical Pkwy, Suite 300, Austin, TX'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('410 Medical Pkwy, Suite 300, Austin, TX'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Emergency Triage'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Emergency Triage'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Emergency Care Notice'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Emergency Care Notice'), findsOneWidget);
    expect(find.byKey(const Key('facilityViewDoctorsButton')), findsOneWidget);
  });
}
