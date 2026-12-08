import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/support_repository.dart';
import 'package:mediconnect/domain/models/support_ticket.dart';

class MockSupportRepository implements SupportRepository {
  MockSupportRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 120),
  });

  final MockDataStore _store;
  final Duration delay;
  int _nextTicketId = 1001;

  @override
  Future<List<FaqItem>> fetchFaqs() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    return _store.faqs;
  }

  @override
  Future<SupportTicket> submitTicket({
    required String subject,
    required String category,
    required String message,
  }) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (subject.trim().length < 4) {
      throw const AppException(
        'Please enter a subject (at least 4 characters).',
        type: AppErrorType.validation,
      );
    }
    if (message.trim().length < 10) {
      throw const AppException(
        'Please describe your question (at least 10 characters).',
        type: AppErrorType.validation,
      );
    }

    final ticket = SupportTicket(
      id: 'SUP-${_nextTicketId++}',
      subject: subject.trim(),
      category: category,
      message: message.trim(),
      createdAt: DateTime.now(),
    );
    _store.supportTickets.insert(0, ticket);
    return ticket;
  }
}
