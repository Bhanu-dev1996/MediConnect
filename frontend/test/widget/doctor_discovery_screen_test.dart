import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/doctors/presentation/doctor_discovery_screen.dart';

void main() {
  testWidgets('filters doctor list by search and shows resettable empty state',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          doctorRepositoryProvider.overrideWithValue(
            MockDoctorRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DoctorDiscoveryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dr. Elena Vance'), findsOneWidget);
    expect(find.text('Dr. Marcus Chen'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('doctorSearchField')), 'Elena');
    await tester.pumpAndSettle();

    expect(find.text('Dr. Elena Vance'), findsOneWidget);
    expect(find.text('Dr. Marcus Chen'), findsNothing);

    await tester.enterText(
        find.byKey(const Key('doctorSearchField')), 'NonexistentXYZ');
    await tester.pumpAndSettle();

    expect(find.text('No doctors match your filters'), findsOneWidget);
    await tester.tap(find.text('Reset Filters'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Elena Vance'), findsOneWidget);
    expect(find.text('Dr. Marcus Chen'), findsOneWidget);
  });

  testWidgets('displays retryable error state when doctor fetch fails',
      (tester) async {
    final store = MockDataStore.seeded();
    final repo = MockDoctorRepository(
      store,
      delay: Duration.zero,
      shouldThrowError: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          doctorRepositoryProvider.overrideWithValue(repo),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const DoctorDiscoveryScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Something went wrong'), findsOneWidget);
    repo.shouldThrowError = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Dr. Elena Vance'), findsOneWidget);
  });
}
