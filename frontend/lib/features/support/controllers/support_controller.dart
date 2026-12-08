import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/support_ticket.dart';

final faqsProvider = FutureProvider<List<FaqItem>>(
  (ref) => ref.read(supportRepositoryProvider).fetchFaqs(),
  retry: (_, _) => null,
);
