import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/search/controllers/global_search_controller.dart';
import 'package:mediconnect/features/search/presentation/global_search_screen.dart';
import 'package:mediconnect/features/search/presentation/search_results_screen.dart';

void main() {
  testWidgets(
      'GlobalSearchScreen enforces 2-char minimum, shows grouped live suggestions, and clears history',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          doctorRepositoryProvider.overrideWithValue(
            MockDoctorRepository(store, delay: Duration.zero),
          ),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
          globalSearchDebounceProvider.overrideWithValue(Duration.zero),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const GlobalSearchScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Browse by category'), findsOneWidget);
    expect(find.text('Recent searches'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('globalSearchInput')), 'c');
    await tester.pump();
    expect(
      find.text(
        'Type at least 2 characters to search doctors, specialties, facilities, or articles.',
      ),
      findsOneWidget,
    );

    await tester.enterText(
      find.byKey(const Key('globalSearchInput')),
      'Cardio',
    );
    await tester.pumpAndSettle();

    expect(find.text('Doctors'), findsAtLeastNWidgets(1));
    expect(find.text('Specialties'), findsAtLeastNWidgets(1));
    expect(find.byKey(const Key('seeAllSearchResultsButton')), findsOneWidget);
    // Personal medical records are excluded from Global Search.
    expect(find.text('Comprehensive Metabolic Panel'), findsNothing);

    await tester.tap(find.byKey(const Key('clearSearchQueryButton')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('clearAllHistoryButton')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('clearAllHistoryButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmClearHistoryButton')));
    await tester.pumpAndSettle();

    expect(find.text('Recent searches'), findsNothing);
  });

  testWidgets(
      'SearchResultsScreen renders tabs, applies filter and sort sheets, and shows empty state',
      (tester) async {
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          mockDataStoreProvider.overrideWithValue(store),
          doctorRepositoryProvider.overrideWithValue(
            MockDoctorRepository(store, delay: Duration.zero),
          ),
          discoveryRepositoryProvider.overrideWithValue(
            MockDiscoveryRepository(store, delay: Duration.zero),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.darkTheme,
          home: const SearchResultsScreen(initialQuery: 'cardiology'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('results found'), findsOneWidget);
    expect(find.text('Dr. Elena Vance'), findsOneWidget);

    await tester.tap(find.byKey(const Key('sortResultsButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lowest Fee'));
    await tester.pumpAndSettle();
    expect(find.text('Lowest Fee'), findsOneWidget);

    await tester.tap(find.byKey(const Key('resultsFilterButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Telehealth available'));
    await tester.tap(find.byKey(const Key('applyResultsFilterButton')));
    await tester.pumpAndSettle();
    expect(find.text('Telehealth'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('searchResultsQueryField')),
      'zzzznonexistent',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No results found'), findsOneWidget);
  });
}
