import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/specialties/presentation/specialties_screen.dart';

void main() {
  testWidgets(
      'SpecialtiesScreen displays 15 categories, filters by search, toggles list view, and handles Pediatrics notice',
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
          home: const SpecialtiesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Healthcare Specialties'), findsOneWidget);
    expect(find.text('All Specialties (15)'), findsOneWidget);
    expect(find.text('Physiotherapy'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('specialtiesSearchField')),
      'Cardio',
    );
    await tester.pumpAndSettle();
    expect(find.text('Matching Specialties (1)'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clearSpecialtiesSearchButton')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('toggleSpecialtiesLayoutButton')));
    await tester.pumpAndSettle();
    expect(
      find.text('Primary care, annual checkups & preventive screenings.'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Pediatrics').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pediatrics').last);
    await tester.pumpAndSettle();
    expect(find.text('Pediatrics Discovery'), findsOneWidget);
    expect(find.byKey(const Key('continueToPediatricsButton')), findsOneWidget);
  });
}
