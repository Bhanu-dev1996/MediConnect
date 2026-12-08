import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ProviderContainer makeContainer({TokenStorage? tokenStorage}) {
    final store = MockDataStore.seeded();
    final storage = tokenStorage ?? InMemoryTokenStorage();
    return ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        tokenStorageProvider.overrideWithValue(storage),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(
            store,
            tokenStorage: storage,
            delay: Duration.zero,
          ),
        ),
      ],
    );
  }

  test('starts unauthenticated when no token is saved', () async {
    final container = makeContainer();
    addTearDown(container.dispose);

    final patient = await container.read(authControllerProvider.future);
    expect(patient, isNull);
  });

  test('signInAsDemo authenticates and persists token across restore', () async {
    final sharedTokenStorage = InMemoryTokenStorage();
    final container = makeContainer(tokenStorage: sharedTokenStorage);
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    final patient =
        await container.read(authControllerProvider.notifier).signInAsDemo();

    expect(patient.fullName, 'Alex Morgan');
    expect(await sharedTokenStorage.readAccessToken(), isNotNull);

    final secondContainer = makeContainer(tokenStorage: sharedTokenStorage);
    addTearDown(secondContainer.dispose);
    final restored = await secondContainer.read(authControllerProvider.future);
    expect(restored?.id, 'patient-001');
  });

  test('signIn validates inputs and honors rememberMe flag', () async {
    final sharedTokenStorage = InMemoryTokenStorage();
    final container = makeContainer(tokenStorage: sharedTokenStorage);
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    final notifier = container.read(authControllerProvider.notifier);

    await expectLater(
      notifier.signIn(email: 'invalid-email', password: 'secret123'),
      throwsA(isA<AppException>()),
    );

    await expectLater(
      notifier.signIn(email: 'alex@example.com', password: '123'),
      throwsA(isA<AppException>()),
    );

    final signedIn = await notifier.signIn(
      email: 'alex@example.com',
      password: 'password123',
      rememberMe: false,
    );
    expect(signedIn.email, 'alex@example.com');

    // Non-remembered session clears on next cold restore.
    final nextContainer = makeContainer(tokenStorage: sharedTokenStorage);
    addTearDown(nextContainer.dispose);
    expect(await nextContainer.read(authControllerProvider.future), isNull);
  });

  test('register, email verification, recovery reset, and family updates work',
      () async {
    final container = makeContainer();
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    final notifier = container.read(authControllerProvider.notifier);

    await notifier.registerAccount(
      fullName: 'Taylor Reed',
      email: 'taylor@example.com',
      phone: '555-0199',
      password: 'Password123!',
    );

    await expectLater(
      notifier.verifyEmail(
        email: 'taylor@example.com',
        otpCode: '000000',
      ),
      throwsA(isA<AppException>()),
    );

    final verified = await notifier.verifyEmail(
      email: 'taylor@example.com',
      otpCode: '123456',
    );
    expect(verified.fullName, 'Taylor Reed');
    expect(verified.isEmailVerified, isTrue);
    expect(verified.isProfileCompleted, isFalse);

    await expectLater(
      notifier.confirmPasswordReset(newPassword: 'NewPassword123!'),
      throwsA(isA<AppException>()),
    );

    await notifier.requestPasswordReset('taylor@example.com');
    expect(await notifier.hasValidRecoverySession(), isTrue);
    await notifier.confirmPasswordReset(newPassword: 'NewPassword123!');

    final withFamily = await notifier.addFamilyMember(
      const FamilyMember(
        id: 'fam-99',
        fullName: 'Sam Reed',
        relationship: 'Sibling',
        bloodGroup: 'B+',
      ),
    );
    expect(withFamily.familyMembers.any((m) => m.id == 'fam-99'), isTrue);
  });
}
