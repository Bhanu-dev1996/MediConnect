import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/prescription_repository.dart';
import 'package:mediconnect/domain/models/prescription.dart';

class MockPrescriptionRepository implements PrescriptionRepository {
  MockPrescriptionRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 180),
    this.shouldThrowError = false,
  });

  final MockDataStore _store;
  final Duration delay;
  bool shouldThrowError;

  @override
  Future<List<Prescription>> fetchPrescriptions(String patientId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (shouldThrowError) {
      throw const AppException(
        'Could not load prescriptions. Please retry.',
        type: AppErrorType.network,
      );
    }
    return _store.prescriptions
        .where((rx) => rx.patientId == patientId)
        .toList();
  }

  @override
  Future<Prescription> requestRefill(String prescriptionId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);

    final index =
        _store.prescriptions.indexWhere((rx) => rx.id == prescriptionId);
    if (index == -1) {
      throw const AppException(
        'Prescription not found.',
        type: AppErrorType.notFound,
      );
    }

    final current = _store.prescriptions[index];
    if (!current.canRequestRefill) {
      throw const AppException(
        'No refills remaining. Please book a follow-up visit with your doctor.',
        type: AppErrorType.validation,
      );
    }

    final updated = current.copyWith(
      refillsRemaining: current.refillsRemaining - 1,
      status: PrescriptionStatus.refillRequested,
    );
    _store.prescriptions[index] = updated;
    return updated;
  }
}
