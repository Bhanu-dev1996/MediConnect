import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/doctor_repository.dart';
import 'package:mediconnect/domain/models/doctor.dart';

class MockDoctorRepository implements DoctorRepository {
  MockDoctorRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 180),
    this.shouldThrowError = false,
  });

  final MockDataStore _store;
  final Duration delay;
  bool shouldThrowError;

  @override
  Future<List<Doctor>> fetchDoctors({
    String query = '',
    String? specialty,
    bool telehealthOnly = false,
    bool availableOnly = false,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (shouldThrowError) {
      throw const AppException(
        'Unable to load doctors right now. Please try again.',
        type: AppErrorType.network,
      );
    }

    final normalizedQuery = query.trim().toLowerCase();
    return _store.doctors.where((doc) {
      if (specialty != null &&
          specialty.isNotEmpty &&
          specialty != 'All' &&
          doc.specialty.toLowerCase() != specialty.toLowerCase()) {
        return false;
      }
      if (telehealthOnly && !doc.supportsTelehealth) {
        return false;
      }
      if (availableOnly && doc.availableSlots.isEmpty) {
        return false;
      }
      if (normalizedQuery.isEmpty) return true;
      return doc.fullName.toLowerCase().contains(normalizedQuery) ||
          doc.specialty.toLowerCase().contains(normalizedQuery) ||
          doc.clinicName.toLowerCase().contains(normalizedQuery);
    }).toList();
  }

  @override
  Future<Doctor?> getDoctorById(String doctorId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (shouldThrowError) {
      throw const AppException(
        'Unable to load doctor profile.',
        type: AppErrorType.network,
      );
    }
    for (final doctor in _store.doctors) {
      if (doctor.id == doctorId) return doctor;
    }
    return null;
  }

  @override
  Future<List<String>> fetchSpecialties() async {
    final specialties = _store.doctors.map((d) => d.specialty).toSet().toList()
      ..sort();
    return ['All', ...specialties];
  }
}
