import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_notification_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/notifications/presentation/notifications_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
      'NotificationsScreen groups by date, filters Unread/category, and clears inbox',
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

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('Yesterday'), findsWidgets);

    await tester.tap(find.byKey(const Key('filterUnreadNotifications')));
    await tester.pumpAndSettle();
    expect(find.text('Lab Report Available'), findsNothing);
    expect(find.text('Upcoming Video Consultation'), findsOneWidget);

    await tester.tap(find.byKey(const Key('filterAllNotifications')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('clearAllNotificationsButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmClearNotificationsButton')));
    await tester.pumpAndSettle();

    expect(find.text("You're all caught up"), findsOneWidget);
  });
}
