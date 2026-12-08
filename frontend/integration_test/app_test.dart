import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mediconnect/app.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('End-to-end onboarding, demo sign-in, and navigation flow',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(Duration.zero),
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
        ],
        child: const MediConnectApp(),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('onboardingSkipButton')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('welcomeSignInButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demoSignInButton')));
    await tester.pumpAndSettle();

    expect(find.text('Alex Morgan'), findsOneWidget);
    expect(find.byKey(const Key('homeGreetingText')), findsOneWidget);

    final bottomNav = find.byKey(const Key('bottomNavBar'));
    await tester.tap(find.descendant(of: bottomNav, matching: find.text('Records')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('vitalsTrendCard')), findsOneWidget);
  });
}
