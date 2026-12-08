import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/app.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/presentation/splash_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingInitAuthRepo extends MockAuthRepository {
  _FailingInitAuthRepo(super.store) : super(delay: Duration.zero);
  bool shouldFail = true;

  @override
  Future<Patient?> restoreSession() async {
    if (shouldFail) {
      throw const AppException('Init error', type: AppErrorType.network);
    }
    return super.restoreSession();
  }
}

void main() {
  testWidgets(
      'shows SplashScreen during startup then transitions to OnboardingScreen by default',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(
            const Duration(milliseconds: 500),
          ),
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(
            MockAuthRepository(store, delay: Duration.zero),
          ),
        ],
        child: const MediConnectApp(),
      ),
    );

    await tester.pump();
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(find.text('healora.'), findsOneWidget);
    expect(find.text('Healthcare, closer to you.'), findsOneWidget);
    expect(find.text('Preparing your experience...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();

    expect(find.byType(SplashScreen), findsNothing);
    expect(
      find.text('Find the right doctor for you.', findRichText: true),
      findsOneWidget,
    );
  });

  testWidgets('shows Error and Retry when initialization fails and recovers',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final repo = _FailingInitAuthRepo(store);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          splashDurationProvider.overrideWithValue(Duration.zero),
          mockDataStoreProvider.overrideWithValue(store),
          authRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MediConnectApp(),
      ),
    );

    await tester.pumpAndSettle();
    expect(find.text('Something went wrong'), findsOneWidget);

    repo.shouldFail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(
      find.text('Find the right doctor for you.', findRichText: true),
      findsOneWidget,
    );
  });
}
