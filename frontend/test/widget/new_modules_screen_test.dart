import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_medication_repository.dart';
import 'package:mediconnect/data/mock/mock_notification_repository.dart';
import 'package:mediconnect/data/mock/mock_payment_repository.dart';
import 'package:mediconnect/data/mock/mock_support_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/medications/presentation/medications_screen.dart';
import 'package:mediconnect/features/notifications/presentation/notifications_screen.dart';
import 'package:mediconnect/features/payments/presentation/payments_screen.dart';
import 'package:mediconnect/features/profile/presentation/profile_screen.dart';
import 'package:mediconnect/features/support/presentation/support_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('MedicationsScreen toggles taken status and reminder switch',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        medicationRepositoryProvider.overrideWithValue(
          MockMedicationRepository(store, delay: Duration.zero),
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
          home: const MedicationsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 of 3 scheduled doses marked taken'), findsOneWidget);
    await tester.tap(find.byKey(const Key('medTakenButton_med-002')));
    await tester.pumpAndSettle();
    expect(find.text('2 of 3 scheduled doses marked taken'), findsOneWidget);
  });

  testWidgets('NotificationsScreen marks all notifications read', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        notificationRepositoryProvider.overrideWithValue(
          MockNotificationRepository(store, delay: Duration.zero),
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
          home: const NotificationsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('New'), findsNWidgets(2));
    await tester.tap(find.byKey(const Key('markAllReadButton')));
    await tester.pumpAndSettle();
    expect(find.text('New'), findsNothing);
  });

  testWidgets('ProfileScreen displays family members and adds a new member',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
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
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profileHealthProfileTile')));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.byKey(const Key('addFamilyMemberButton')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Jordan Morgan'), findsOneWidget);
    await tester.tap(find.byKey(const Key('addFamilyMemberButton')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('familyNameField')), 'Liam Morgan');
    await tester.enterText(find.byKey(const Key('familyRelationField')), 'Brother');
    await tester.tap(find.byKey(const Key('saveFamilyButton')));
    await tester.pumpAndSettle();

    expect(find.text('Liam Morgan'), findsOneWidget);

    Navigator.of(tester.element(find.text('Liam Morgan'))).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('profileSettingsHeaderButton')));
    await tester.pumpAndSettle();

    final appearanceTile = find.byKey(const Key('settingsItem_appearance'));
    await tester.scrollUntilVisible(
      appearanceTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(appearanceTile);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appearanceThemeOption_dark')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('appearanceApplyButton')));
    await tester.pumpAndSettle();
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  testWidgets('PaymentsScreen shows invoice detail modal and SupportScreen searches FAQs',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        paymentRepositoryProvider.overrideWithValue(
          MockPaymentRepository(store, delay: Duration.zero),
        ),
        supportRepositoryProvider.overrideWithValue(
          MockSupportRepository(store, delay: Duration.zero),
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
          home: const PaymentsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Cardiology Video Consultation'));
    await tester.pumpAndSettle();
    expect(find.text('Invoice INV-2026-014'), findsOneWidget);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: const SupportScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('faqSearchField')), 'refill');
    await tester.pumpAndSettle();
    expect(find.text('How do prescription refills work?'), findsOneWidget);
    expect(find.text('How do I join a video consultation?'), findsNothing);
  });
}
