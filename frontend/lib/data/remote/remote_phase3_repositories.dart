import 'package:dio/dio.dart';
import 'package:mediconnect/core/network/api_client.dart';
import 'package:mediconnect/data/remote/api_mappers.dart';
import 'package:mediconnect/data/repositories/appointment_repository.dart';
import 'package:mediconnect/data/repositories/consultation_repository.dart';
import 'package:mediconnect/data/repositories/medical_record_repository.dart';
import 'package:mediconnect/data/repositories/medication_repository.dart';
import 'package:mediconnect/data/repositories/payment_repository.dart';
import 'package:mediconnect/data/repositories/prescription_repository.dart';
import 'package:mediconnect/data/repositories/support_repository.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/domain/models/medication_schedule.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/domain/models/prescription.dart';
import 'package:mediconnect/domain/models/support_ticket.dart';

class RemoteAppointmentRepository implements AppointmentRepository {
  RemoteAppointmentRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<Appointment>> fetchAppointments(String patientId) async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/appointments');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(appointmentFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Appointment> bookAppointment({
    required String patientId,
    required String doctorId,
    required DateTime scheduledAt,
    required VisitType visitType,
    required String reason,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/appointments',
        data: {
          'doctor_id': doctorId,
          'scheduled_at': scheduledAt.toUtc().toIso8601String(),
          'visit_type': visitTypeToApi(visitType),
          'reason': reason,
        },
      );
      return appointmentFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Appointment> rescheduleAppointment({
    required String appointmentId,
    required DateTime newScheduledAt,
  }) async {
    try {
      final response = await _client.dio.patch<Map<String, dynamic>>(
        '/appointments/$appointmentId/reschedule',
        data: {
          'scheduled_at': newScheduledAt.toUtc().toIso8601String(),
        },
      );
      return appointmentFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Appointment> cancelAppointment(String appointmentId) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/appointments/$appointmentId/cancel',
      );
      return appointmentFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}

class RemoteMedicationRepository implements MedicationRepository {
  RemoteMedicationRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<MedicationSchedule>> fetchSchedules(String patientId) async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/medications');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(medicationScheduleFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<MedicationSchedule> toggleReminder(String scheduleId) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/medications/$scheduleId/toggle-reminder',
      );
      return medicationScheduleFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<MedicationSchedule> toggleTakenToday(String scheduleId) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/medications/$scheduleId/toggle-taken',
      );
      return medicationScheduleFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}

class RemoteMedicalRecordRepository implements MedicalRecordRepository {
  RemoteMedicalRecordRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<MedicalRecord>> fetchRecords({
    required String patientId,
    RecordCategory? category,
    String query = '',
  }) async {
    try {
      final params = <String, dynamic>{};
      if (category != null) {
        params['category'] = recordCategoryToApi(category);
      }
      if (query.trim().isNotEmpty) {
        params['q'] = query.trim();
      }
      final response = await _client.dio.get<List<dynamic>>(
        '/records',
        queryParameters: params,
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(medicalRecordFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<MedicalRecord?> getRecordById(String recordId) async {
    try {
      final response =
          await _client.dio.get<Map<String, dynamic>>('/records/$recordId');
      final data = response.data;
      if (data == null) return null;
      return medicalRecordFromJson(data);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<MedicalRecord> addRecord({
    required String patientId,
    required String title,
    required RecordCategory category,
    required String providerName,
    required String facilityName,
    required DateTime recordedDate,
    required String summary,
    String? attachmentLabel,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/records',
        data: {
          'title': title,
          'category': recordCategoryToApi(category),
          'provider_name': providerName,
          'facility_name': facilityName,
          'recorded_date': recordedDate.toUtc().toIso8601String(),
          'summary': summary,
          if (attachmentLabel != null && attachmentLabel.trim().isNotEmpty)
            'attachment_label': attachmentLabel.trim(),
        },
      );
      return medicalRecordFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<MedicalRecord> updateRecord(MedicalRecord record) async {
    try {
      final response = await _client.dio.put<Map<String, dynamic>>(
        '/records/${record.id}',
        data: {
          'title': record.title,
          'category': recordCategoryToApi(record.category),
          'provider_name': record.providerName,
          'facility_name': record.facilityName,
          'recorded_date': record.recordedDate.toUtc().toIso8601String(),
          'summary': record.summary,
          if (record.attachmentLabel != null)
            'attachment_label': record.attachmentLabel,
        },
      );
      return medicalRecordFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> deleteRecord(String recordId) async {
    try {
      await _client.dio.delete<void>('/records/$recordId');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}

class RemoteConsultationRepository implements ConsultationRepository {
  RemoteConsultationRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<ConsultationMessage>> fetchMessages(String appointmentId) async {
    try {
      final response = await _client.dio.get<List<dynamic>>(
        '/consultations/$appointmentId/messages',
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(consultationMessageFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<ConsultationMessage> sendPatientMessage({
    required String appointmentId,
    required String patientName,
    required String content,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/consultations/$appointmentId/messages',
        data: {
          'sender_name': patientName,
          'content': content,
        },
      );
      return consultationMessageFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<ConsultationMessage> generateDoctorReply({
    required String appointmentId,
    required String doctorName,
    required String patientMessage,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/consultations/$appointmentId/doctor-reply',
        data: {
          'doctor_name': doctorName,
          'patient_message': patientMessage,
        },
      );
      return consultationMessageFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}

class RemotePrescriptionRepository implements PrescriptionRepository {
  RemotePrescriptionRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<Prescription>> fetchPrescriptions(String patientId) async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/prescriptions');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(prescriptionFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Prescription> requestRefill(String prescriptionId) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/prescriptions/$prescriptionId/refill',
      );
      return prescriptionFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}

class RemotePaymentRepository implements PaymentRepository {
  RemotePaymentRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<PaymentInvoice>> fetchInvoices(String patientId) async {
    try {
      final response =
          await _client.dio.get<List<dynamic>>('/payments/invoices');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(paymentInvoiceFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<PaymentInvoice> processCheckout({
    required String patientId,
    required String appointmentId,
    required String title,
    required String doctorName,
    required double amount,
    required PaymentMethod method,
    String? methodDetail,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/payments/checkout',
        data: {
          'appointment_id': appointmentId,
          'title': title,
          'doctor_name': doctorName,
          'amount': amount,
          'method': paymentMethodToApi(method),
          if (methodDetail != null && methodDetail.trim().isNotEmpty)
            'method_detail': methodDetail.trim(),
        },
      );
      return paymentInvoiceFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}

class RemoteSupportRepository implements SupportRepository {
  RemoteSupportRepository(this._client);

  final ApiClient _client;

  @override
  Future<List<FaqItem>> fetchFaqs() async {
    try {
      final response = await _client.dio.get<List<dynamic>>('/support/faqs');
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(faqItemFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<SupportTicket> submitTicket({
    required String subject,
    required String category,
    required String message,
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/support/tickets',
        data: {
          'subject': subject,
          'category': category,
          'message': message,
        },
      );
      return supportTicketFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }
}
