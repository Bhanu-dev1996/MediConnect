import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_medical_record_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<ProviderContainer> makeSignedInContainer(MockDataStore store) async {
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        medicalRecordRepositoryProvider.overrideWithValue(
          MockMedicalRecordRepository(store, delay: Duration.zero),
        ),
      ],
    );
    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();
    return container;
  }

  test('filters records by category and query and validates additions', () async {
    final store = MockDataStore.seeded();
    final container = await makeSignedInContainer(store);
    addTearDown(container.dispose);

    final all = await container.read(recordsControllerProvider.future);
    expect(all.length, 4);

    container
        .read(recordsFilterProvider.notifier)
        .setCategory(RecordCategory.labResult);
    final labs = await container.read(recordsControllerProvider.future);
    expect(labs.length, 1);
    expect(labs.first.title, contains('Lipid'));

    container.read(recordsFilterProvider.notifier).reset();
    final controller = container.read(recordsControllerProvider.notifier);

    await expectLater(
      controller.addRecord(
        title: 'ab',
        category: RecordCategory.vitals,
        providerName: 'Self',
        facilityName: 'Home',
        recordedDate: DateTime.now(),
        summary: 'Short',
      ),
      throwsA(isA<AppException>()),
    );

    final added = await controller.addRecord(
      title: 'Vitamin D 25-Hydroxy Panel',
      category: RecordCategory.labResult,
      providerName: 'Dr. Marcus Chen',
      facilityName: 'Oakwood Lab',
      recordedDate: DateTime.now(),
      summary: 'Level measured at 38 ng/mL, within optimal range.',
      attachmentLabel: 'vit_d.pdf',
    );
    expect(added.title, 'Vitamin D 25-Hydroxy Panel');

    final updated = await container.read(recordsControllerProvider.future);
    expect(updated.length, 5);
    expect(updated.first.id, added.id);
  });
}
