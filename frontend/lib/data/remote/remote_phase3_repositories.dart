import 'dart:typed_data';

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

  @override
  Future<MedicalRecord> uploadAndCreateRecord({
    required String patientId,
    required String clientSubmissionId,
    required String title,
    required RecordCategory category,
    required DateTime recordDate,
    required String doctorName,
    required String facilityName,
    required String notes,
    required List<String> tags,
    required List<UploadAttachmentPayload> attachments,
    void Function(int fileIndex, int totalFiles, double progress)? onProgress,
  }) async {
    try {
      final totalBytes = attachments.fold<int>(0, (s, a) => s + a.bytes.length);
      final sessRes = await _client.dio.post<Map<String, dynamic>>(
        '/records/upload-sessions',
        data: {
          'client_submission_id': clientSubmissionId,
          'expected_attachment_count': attachments.length,
          'expected_total_bytes': totalBytes,
        },
      );
      final sessionId = sessRes.data?['id'] as String? ?? '';

      final uploadedIds = <String>[];
      for (var i = 0; i < attachments.length; i++) {
        final att = attachments[i];
        onProgress?.call(i + 1, attachments.length, 0.05);
        final form = FormData.fromMap({
          'file': MultipartFile.fromBytes(
            att.bytes,
            filename: att.fileName,
          ),
          'client_attachment_id': att.clientAttachmentId,
          'display_order': att.displayOrder,
        });
        final upRes = await _client.dio.post<Map<String, dynamic>>(
          '/records/upload-sessions/$sessionId/attachments',
          data: form,
          options: Options(contentType: 'multipart/form-data'),
          onSendProgress: (sent, total) {
            if (total > 0) {
              onProgress?.call(i + 1, attachments.length, sent / total);
            }
          },
        );
        final fileId = upRes.data?['id'] as String?;
        if (fileId != null && fileId.isNotEmpty) {
          uploadedIds.add(fileId);
        }
        onProgress?.call(i + 1, attachments.length, 1.0);
      }

      final finRes = await _client.dio.post<Map<String, dynamic>>(
        '/records/upload-sessions/$sessionId/finalize',
        data: {
          'title': title.trim(),
          'category': recordCategoryToApi(category),
          'record_date': recordDate.toUtc().toIso8601String(),
          'doctor_name': doctorName.trim().isEmpty ? null : doctorName.trim(),
          'facility_name': facilityName.trim().isEmpty ? null : facilityName.trim(),
          'notes': notes.trim(),
          'tags': tags,
          'attachment_ids': uploadedIds,
        },
      );
      return medicalRecordFromJson(finRes.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<MedicalRecord> patchRecordMetadata({
    required String recordId,
    required int expectedVersion,
    required String title,
    required RecordCategory category,
    required DateTime recordDate,
    required String doctorName,
    required String facilityName,
    required String notes,
    required List<String> tags,
    List<String>? attachmentOrderIds,
    List<String> removedAttachmentIds = const [],
    List<UploadAttachmentPayload> newAttachments = const [],
    String? clientSubmissionId,
    void Function(int fileIndex, int totalFiles, double progress)?
        onUploadProgress,
  }) async {
    try {
      String? addSessionId;
      if (newAttachments.isNotEmpty) {
        final totalBytes =
            newAttachments.fold<int>(0, (s, a) => s + a.bytes.length);
        final subId = clientSubmissionId ??
            'edit-${DateTime.now().millisecondsSinceEpoch}-${recordId.hashCode}';
        final sessRes = await _client.dio.post<Map<String, dynamic>>(
          '/records/upload-sessions',
          data: {
            'client_submission_id': subId,
            'expected_attachment_count': newAttachments.length,
            'expected_total_bytes': totalBytes,
          },
        );
        addSessionId = sessRes.data?['id'] as String?;
        for (var i = 0; i < newAttachments.length; i++) {
          final att = newAttachments[i];
          onUploadProgress?.call(i + 1, newAttachments.length, 0.05);
          final form = FormData.fromMap({
            'file': MultipartFile.fromBytes(
              att.bytes,
              filename: att.fileName,
            ),
            'client_attachment_id': att.clientAttachmentId,
            'display_order': att.displayOrder,
          });
          await _client.dio.post<Map<String, dynamic>>(
            '/records/upload-sessions/$addSessionId/attachments',
            data: form,
            options: Options(contentType: 'multipart/form-data'),
            onSendProgress: (sent, total) {
              if (total > 0) {
                onUploadProgress?.call(
                    i + 1, newAttachments.length, sent / total);
              }
            },
          );
          onUploadProgress?.call(i + 1, newAttachments.length, 1.0);
        }
      }

      final response = await _client.dio.patch<Map<String, dynamic>>(
        '/records/$recordId',
        data: {
          'expected_version': expectedVersion,
          'title': title.trim(),
          'category': recordCategoryToApi(category),
          'record_date': recordDate.toUtc().toIso8601String(),
          'doctor_name': doctorName.trim(),
          'facility_name': facilityName.trim(),
          'notes': notes.trim(),
          'tags': tags,
          if (attachmentOrderIds != null)
            'attachment_order_ids': attachmentOrderIds,
          if (removedAttachmentIds.isNotEmpty)
            'removed_attachment_ids': removedAttachmentIds,
          if (addSessionId != null) 'add_upload_session_id': addSessionId,
        },
      );
      return medicalRecordFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<DeletionRequestStatus> deleteRecordAsync(String recordId) async {
    try {
      final response = await _client.dio.delete<Map<String, dynamic>>(
        '/records/$recordId',
        queryParameters: {'async_delete': true},
      );
      return deletionRequestStatusFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Phase6StorageSummary> fetchStorageSummary() async {
    try {
      final response = await _client.dio.get<Map<String, dynamic>>(
        '/records/storage/summary',
      );
      return phase6StorageSummaryFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<StorageBreakdownItem>> fetchStorageBreakdown(String groupBy) async {
    try {
      final response = await _client.dio.get<Map<String, dynamic>>(
        '/records/storage/breakdown',
        queryParameters: {'group_by': groupBy, 'include_empty': true},
      );
      final items = response.data?['items'] as List<dynamic>? ?? const [];
      return items
          .whereType<Map<String, dynamic>>()
          .map(storageBreakdownItemFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<DeletionRequestStatus>> fetchPendingCleanup() async {
    try {
      final response = await _client.dio.get<List<dynamic>>(
        '/records/storage/pending-cleanup',
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(deletionRequestStatusFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<DeletionRequestStatus> reconcileDeletionRequest(String requestId) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/records/deletions/$requestId/reconcile',
      );
      return deletionRequestStatusFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<List<IncompleteUploadSession>> fetchIncompleteUploadSessions() async {
    try {
      final response = await _client.dio.get<List<dynamic>>(
        '/records/upload-sessions',
      );
      return (response.data ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(incompleteUploadSessionFromJson)
          .toList();
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<void> cancelUploadSession(String sessionId) async {
    try {
      await _client.dio.delete<void>('/records/upload-sessions/$sessionId');
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<AttachmentAccessInfo> requestAttachmentAccess({
    required String recordId,
    required String attachmentId,
    String purpose = 'view',
  }) async {
    try {
      final response = await _client.dio.post<Map<String, dynamic>>(
        '/records/$recordId/attachments/$attachmentId/access',
        data: {'purpose': purpose},
      );
      return attachmentAccessInfoFromJson(response.data ?? const {});
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Uint8List> downloadAttachmentBytes(String accessUrl) async {
    try {
      final apiUri = Uri.parse(_client.dio.options.baseUrl);
      final origin =
          '${apiUri.scheme}://${apiUri.host}${apiUri.hasPort ? ':${apiUri.port}' : ''}';
      final fullUrl = accessUrl.startsWith('http') ? accessUrl : '$origin$accessUrl';
      final signedDio = Dio();
      final response = await signedDio.get<List<int>>(
        fullUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
    } on DioException catch (e) {
      throw ApiClient.mapDioError(e);
    }
  }

  @override
  Future<Uint8List> exportRecordZip({
    required String recordId,
    required List<String> attachmentIds,
    bool includeSummary = false,
    bool includeProvider = false,
    bool includeNotes = false,
    bool includeTags = false,
    String fileName = 'healora-export',
  }) async {
    try {
      final response = await _client.dio.post<List<int>>(
        '/records/$recordId/export-zip',
        data: {
          'attachment_ids': attachmentIds,
          'include_summary': includeSummary,
          'include_provider': includeProvider,
          'include_notes': includeNotes,
          'include_tags': includeTags,
          'file_name': fileName,
        },
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(response.data ?? const []);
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
