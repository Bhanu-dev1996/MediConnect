import 'package:mediconnect/domain/models/prescription.dart';

/// Contract for fetching prescriptions and requesting pharmacy refills.
abstract class PrescriptionRepository {
  Future<List<Prescription>> fetchPrescriptions(String patientId);
  Future<Prescription> requestRefill(String prescriptionId);
}
