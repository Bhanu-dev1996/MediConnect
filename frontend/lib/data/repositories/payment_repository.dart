import 'package:mediconnect/domain/models/payment_invoice.dart';

/// Contract for simulated consultation checkout, invoices, and payment history.
abstract class PaymentRepository {
  Future<List<PaymentInvoice>> fetchInvoices(String patientId);

  Future<PaymentInvoice> processCheckout({
    required String patientId,
    required String appointmentId,
    required String title,
    required String doctorName,
    required double amount,
    required PaymentMethod method,
    String? methodDetail,
  });
}
