import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/repositories/payment_repository.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';

class MockPaymentRepository implements PaymentRepository {
  MockPaymentRepository(
    this._store, {
    this.delay = const Duration(milliseconds: 160),
  });

  final MockDataStore _store;
  final Duration delay;
  int _nextInvoiceNumber = 15;

  @override
  Future<List<PaymentInvoice>> fetchInvoices(String patientId) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    final items = _store.invoices
        .where((i) => i.patientId == patientId)
        .toList()
      ..sort((a, b) => b.issuedAt.compareTo(a.issuedAt));
    return items;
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
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (amount <= 0) {
      throw const AppException(
        'Invoice amount must be greater than zero.',
        type: AppErrorType.validation,
      );
    }

    final invoice = PaymentInvoice(
      id: 'INV-2026-0${_nextInvoiceNumber++}',
      patientId: patientId,
      appointmentId: appointmentId,
      title: title,
      doctorName: doctorName,
      amount: amount,
      method: method,
      status: PaymentStatus.paid,
      issuedAt: DateTime.now(),
      methodDetail: methodDetail ??
          switch (method) {
            PaymentMethod.card => 'Visa •••• 4242',
            PaymentMethod.upi => 'alex@upi (Simulated)',
            PaymentMethod.insurance => 'BlueCross Copay',
          },
    );
    _store.invoices.insert(0, invoice);
    return invoice;
  }
}
