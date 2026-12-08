enum MessageSender { patient, doctor, system }

class ConsultationMessage {
  const ConsultationMessage({
    required this.id,
    required this.appointmentId,
    required this.sender,
    required this.senderName,
    required this.content,
    required this.sentAt,
  });

  final String id;
  final String appointmentId;
  final MessageSender sender;
  final String senderName;
  final String content;
  final DateTime sentAt;
}
