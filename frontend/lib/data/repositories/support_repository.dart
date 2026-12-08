import 'package:mediconnect/domain/models/support_ticket.dart';

/// Contract for searchable FAQs and simulated patient support requests.
abstract class SupportRepository {
  Future<List<FaqItem>> fetchFaqs();

  Future<SupportTicket> submitTicket({
    required String subject,
    required String category,
    required String message,
  });
}
