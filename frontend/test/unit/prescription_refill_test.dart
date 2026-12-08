import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_prescription_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/prescription.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/prescriptions/controllers/prescriptions_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('requestRefill decrements refills and rejects zero-refill items', () async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        prescriptionRepositoryProvider.overrideWithValue(
          MockPrescriptionRepository(store, delay: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();
    final list = await container.read(prescriptionsControllerProvider.future);
    expect(list.length, 3);

    final controller =
        container.read(prescriptionsControllerProvider.notifier);

    final updated = await controller.requestRefill('rx-001');
    expect(updated.refillsRemaining, 1);
    expect(updated.status, PrescriptionStatus.refillRequested);

    await expectLater(
      controller.requestRefill('rx-002'),
      throwsA(
        isA<AppException>()
            .having((e) => e.type, 'type', AppErrorType.validation),
      ),
    );
  });
}
