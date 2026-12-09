import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/core/storage/token_storage.dart';
import 'package:mediconnect/data/mock/mock_appointment_repository.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_consultation_repository.dart';
import 'package:mediconnect/data/mock/mock_discovery_repository.dart';
import 'package:mediconnect/data/mock/mock_doctor_repository.dart';
import 'package:mediconnect/data/mock/mock_medical_record_repository.dart';
import 'package:mediconnect/data/mock/mock_medication_repository.dart';
import 'package:mediconnect/data/mock/mock_notification_repository.dart';
import 'package:mediconnect/data/mock/mock_payment_repository.dart';
import 'package:mediconnect/data/mock/mock_prescription_repository.dart';
import 'package:mediconnect/data/mock/mock_support_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/remote/remote_auth_repository.dart';
import 'package:mediconnect/data/remote/remote_discovery_repository.dart';
import 'package:mediconnect/data/remote/remote_doctor_repository.dart';
import 'package:mediconnect/data/remote/remote_notification_repository.dart';
import 'package:mediconnect/data/remote/remote_phase3_repositories.dart';
import 'package:mediconnect/data/repositories/appointment_repository.dart';
import 'package:mediconnect/data/repositories/auth_repository.dart';
import 'package:mediconnect/data/repositories/consultation_repository.dart';
import 'package:mediconnect/data/repositories/discovery_repository.dart';
import 'package:mediconnect/data/repositories/doctor_repository.dart';
import 'package:mediconnect/data/repositories/medical_record_repository.dart';
import 'package:mediconnect/data/repositories/medication_repository.dart';
import 'package:mediconnect/data/repositories/notification_repository.dart';
import 'package:mediconnect/data/repositories/payment_repository.dart';
import 'package:mediconnect/data/repositories/prescription_repository.dart';
import 'package:mediconnect/data/repositories/support_repository.dart';

const bool _useMockData = bool.fromEnvironment(
  'USE_MOCK_DATA',
  defaultValue: false,
);

/// Secure token storage & Dio client wired for Python FastAPI integration.
final tokenStorageProvider = Provider<TokenStorage>(
  (ref) => SecureTokenStorage(),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(tokenStorage: ref.watch(tokenStorageProvider)),
);

/// Fallback mock store for offline prototype modules (Phase 3+).
final mockDataStoreProvider = Provider<MockDataStore>(
  (ref) => MockDataStore.seeded(),
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => _useMockData
      ? MockAuthRepository(
          ref.watch(mockDataStoreProvider),
          tokenStorage: ref.watch(tokenStorageProvider),
        )
      : RemoteAuthRepository(
          ref.watch(apiClientProvider),
          tokenStorage: ref.watch(tokenStorageProvider),
        ),
);

final doctorRepositoryProvider = Provider<DoctorRepository>(
  (ref) => _useMockData
      ? MockDoctorRepository(ref.watch(mockDataStoreProvider))
      : RemoteDoctorRepository(ref.watch(apiClientProvider)),
);

final appointmentRepositoryProvider = Provider<AppointmentRepository>(
  (ref) => _useMockData
      ? MockAppointmentRepository(ref.watch(mockDataStoreProvider))
      : RemoteAppointmentRepository(ref.watch(apiClientProvider)),
);

final medicalRecordRepositoryProvider = Provider<MedicalRecordRepository>(
  (ref) => _useMockData
      ? MockMedicalRecordRepository(ref.watch(mockDataStoreProvider))
      : RemoteMedicalRecordRepository(ref.watch(apiClientProvider)),
);

final prescriptionRepositoryProvider = Provider<PrescriptionRepository>(
  (ref) => _useMockData
      ? MockPrescriptionRepository(ref.watch(mockDataStoreProvider))
      : RemotePrescriptionRepository(ref.watch(apiClientProvider)),
);

final consultationRepositoryProvider = Provider<ConsultationRepository>(
  (ref) => _useMockData
      ? MockConsultationRepository(ref.watch(mockDataStoreProvider))
      : RemoteConsultationRepository(ref.watch(apiClientProvider)),
);

final medicationRepositoryProvider = Provider<MedicationRepository>(
  (ref) => _useMockData
      ? MockMedicationRepository(ref.watch(mockDataStoreProvider))
      : RemoteMedicationRepository(ref.watch(apiClientProvider)),
);

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => _useMockData
      ? MockNotificationRepository(ref.watch(mockDataStoreProvider))
      : RemoteNotificationRepository(ref.watch(apiClientProvider)),
);

final paymentRepositoryProvider = Provider<PaymentRepository>(
  (ref) => _useMockData
      ? MockPaymentRepository(ref.watch(mockDataStoreProvider))
      : RemotePaymentRepository(ref.watch(apiClientProvider)),
);

final supportRepositoryProvider = Provider<SupportRepository>(
  (ref) => _useMockData
      ? MockSupportRepository(ref.watch(mockDataStoreProvider))
      : RemoteSupportRepository(ref.watch(apiClientProvider)),
);

final discoveryRepositoryProvider = Provider<DiscoveryRepository>(
  (ref) => _useMockData
      ? MockDiscoveryRepository(ref.watch(mockDataStoreProvider))
      : RemoteDiscoveryRepository(ref.watch(apiClientProvider)),
);
