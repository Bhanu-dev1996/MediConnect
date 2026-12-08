enum PaymentStatus {
  paid('Paid'),
  pending('Pending'),
  refunded('Refunded');

  const PaymentStatus(this.label);
  final String label;
}

enum PaymentMethod {
  card('Card'),
  upi('UPI / Instant'),
  insurance('Insurance Copay');

  const PaymentMethod(this.label);
  final String label;
}

class PaymentInvoice {
  const PaymentInvoice({
    required this.id,
    required this.patientId,
    required this.appointmentId,
    required this.title,
    required this.doctorName,
    required this.amount,
    required this.method,
    required this.status,
    required this.issuedAt,
    this.methodDetail,
  });

  final String id;
  final String patientId;
  final String appointmentId;
  final String title;
  final String doctorName;
  final double amount;
  final PaymentMethod method;
  final PaymentStatus status;
  final DateTime issuedAt;
  final String? methodDetail;
}
