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
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/home/presentation/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('dashboardGreeting returns time-of-day greetings accurately', () {
    expect(dashboardGreeting(DateTime(2026, 12, 8, 8, 30)), 'Good morning');
    expect(dashboardGreeting(DateTime(2026, 12, 8, 14, 0)), 'Good afternoon');
    expect(dashboardGreeting(DateTime(2026, 12, 8, 19, 15)), 'Good evening');
    expect(dashboardGreeting(DateTime(2026, 12, 8, 22, 0)), 'Hello');
    expect(dashboardGreeting(DateTime(2026, 12, 8, 3, 0)), 'Hello');
  });

  testWidgets(
      'HomeScreen renders P2-01 sections, offline banner, and discovery cards',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        tokenStorageProvider.overrideWithValue(InMemoryTokenStorage()),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(
            store,
            delay: Duration.zero,
            tokenStorage: InMemoryTokenStorage(),
          ),
        ),
        discoveryRepositoryProvider.overrideWithValue(
          MockDiscoveryRepository(store, delay: Duration.zero),
        ),
        dashboardOfflineProvider.overrideWithValue(true),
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
          home: const HomeScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(
      find.text("You're offline. Showing cached dashboard data."),
      findsOneWidget,
    );
    expect(find.text('Your health, cared for.'), findsOneWidget);
    expect(find.text('Quick Actions'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Upcoming Appointment'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Upcoming Appointment'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Specialties'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Specialties'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Recommended Doctors'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Recommended Doctors'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Nearby Facilities'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Healora Medical Centre'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Health Tips'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Health Tips'), findsOneWidget);
  });
}
