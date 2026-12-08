import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

void main() {
  ProviderContainer makeContainer({MockDoctorRepository? repo}) {
    final store = MockDataStore.seeded();
    return ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        doctorRepositoryProvider.overrideWithValue(
          repo ?? MockDoctorRepository(store, delay: Duration.zero),
        ),
      ],
    );
  }

  test('filters doctors by query, specialty, and telehealth', () async {
    final container = makeContainer();
    addTearDown(container.dispose);

    final allDoctors = await container.read(doctorsProvider.future);
    expect(allDoctors.length, 6);

    final filter = container.read(doctorFilterProvider.notifier);
    filter.setSpecialty('Cardiology');
    final cardiology = await container.read(doctorsProvider.future);
    expect(cardiology.length, 1);
    expect(cardiology.first.fullName, 'Dr. Elena Vance');

    filter.reset();
    filter.setQuery('oakwood');
    final byClinic = await container.read(doctorsProvider.future);
    expect(byClinic.length, 1);
    expect(byClinic.first.fullName, 'Dr. Marcus Chen');

    filter.reset();
    filter.toggleTelehealthOnly();
    final telehealth = await container.read(doctorsProvider.future);
    expect(telehealth.every((d) => d.supportsTelehealth), isTrue);
    expect(telehealth.length, 5);
  });

  test('surfaces repository error state when doctor fetch fails', () async {
    final store = MockDataStore.seeded();
    final failingRepo = MockDoctorRepository(
      store,
      delay: Duration.zero,
      shouldThrowError: true,
    );
    final container = makeContainer(repo: failingRepo);
    addTearDown(container.dispose);

    await expectLater(
      container.read(doctorsProvider.future),
      throwsException,
    );
  });
}
