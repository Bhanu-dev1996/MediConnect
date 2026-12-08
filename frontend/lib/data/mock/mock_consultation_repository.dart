import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/consultation_repository.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';

class MockConsultationRepository implements ConsultationRepository {
  MockConsultationRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 120),
    this.replyDelay = const Duration(milliseconds: 450),
  });

  final MockDataStore _store;
  final Duration delay;
  final Duration replyDelay;
  int _nextId = 100;

  @override
  Future<List<ConsultationMessage>> fetchMessages(String appointmentId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final existing = _store.messagesByAppointment[appointmentId];
    if (existing != null) {
      return List<ConsultationMessage>.from(existing);
    }
    final seed = [
      ConsultationMessage(
        id: 'msg-${_nextId++}',
        appointmentId: appointmentId,
        sender: MessageSender.system,
        senderName: 'MediConnect',
        content:
            'Simulated consultation room ready. Messages sent here stay local to this demo.',
        sentAt: DateTime.now(),
      ),
    ];
    _store.messagesByAppointment[appointmentId] = seed;
    return List<ConsultationMessage>.from(seed);
  }

  @override
  Future<ConsultationMessage> sendPatientMessage({
    required String appointmentId,
    required String patientName,
    required String content,
  }) async {
    final trimmed = content.trim();
    final msg = ConsultationMessage(
      id: 'msg-${_nextId++}',
      appointmentId: appointmentId,
      sender: MessageSender.patient,
      senderName: patientName,
      content: trimmed,
      sentAt: DateTime.now(),
    );
    _store.messagesByAppointment
        .putIfAbsent(appointmentId, () => [])
        .add(msg);
    return msg;
  }

  @override
  Future<ConsultationMessage> generateDoctorReply({
    required String appointmentId,
    required String doctorName,
    required String patientMessage,
  }) async {
    if (replyDelay > Duration.zero) await Future<void>.delayed(replyDelay);

    final lower = patientMessage.toLowerCase();
    final replyText = lower.contains('refill') || lower.contains('medication')
        ? 'Thanks for letting me know. I have noted your medication question and will review your prescription status during this visit.'
        : lower.contains('pain') || lower.contains('dizzy') || lower.contains('symptom')
            ? 'Thank you for sharing those symptoms. Let us walk through when they started and whether anything eases them.'
            : 'Got it, thank you for the update. Let us review your chart together right now.';

    final reply = ConsultationMessage(
      id: 'msg-${_nextId++}',
      appointmentId: appointmentId,
      sender: MessageSender.doctor,
      senderName: doctorName,
      content: replyText,
      sentAt: DateTime.now(),
    );
    _store.messagesByAppointment
        .putIfAbsent(appointmentId, () => [])
        .add(reply);
    return reply;
  }
}
