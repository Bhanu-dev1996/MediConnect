import 'package:mediconnect/domain/models/doctor.dart';

/// Contract for querying clinicians and their open booking slots.
abstract class DoctorRepository {
  Future<List<Doctor>> fetchDoctors({
    String query = '',
    String? specialty,
    bool telehealthOnly = false,
    bool availableOnly = false,
  });

  Future<Doctor?> getDoctorById(String doctorId);
  Future<List<String>> fetchSpecialties();
}
