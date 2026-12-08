import 'package:mediconnect/domain/models/consultation_message.dart';

/// Contract for telehealth consultation messaging and session signaling.
///
/// Production compliance note: Replace simulated messaging/media with an
/// encrypted WebRTC/telehealth SDK (SRTP/DTLS) backed by BAA-covered servers
/// and ephemeral room tokens.
abstract class ConsultationRepository {
  Future<List<ConsultationMessage>> fetchMessages(String appointmentId);

  Future<ConsultationMessage> sendPatientMessage({
    required String appointmentId,
    required String patientName,
    required String content,
  });

  Future<ConsultationMessage> generateDoctorReply({
    required String appointmentId,
    required String doctorName,
    required String patientMessage,
  });
}
