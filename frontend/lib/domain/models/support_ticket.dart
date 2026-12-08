class FaqItem {
  const FaqItem({
    required this.id,
    required this.category,
    required this.question,
    required this.answer,
  });

  final String id;
  final String category;
  final String question;
  final String answer;
}

class SupportTicket {
  const SupportTicket({
    required this.id,
    required this.subject,
    required this.category,
    required this.message,
    required this.createdAt,
  });

  final String id;
  final String subject;
  final String category;
  final String message;
  final DateTime createdAt;
}
