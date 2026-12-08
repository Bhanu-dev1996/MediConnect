import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

final paymentsControllerProvider =
    AsyncNotifierProvider<PaymentsController, List<PaymentInvoice>>(
  PaymentsController.new,
  retry: (_, _) => null,
);

class PaymentsController extends AsyncNotifier<List<PaymentInvoice>> {
  @override
  Future<List<PaymentInvoice>> build() async {
    final patient = ref.watch(authControllerProvider).value;
    if (patient == null) return [];
    return ref.read(paymentRepositoryProvider).fetchInvoices(patient.id);
  }

  Future<PaymentInvoice> processCheckout({
    required String appointmentId,
    required String title,
    required String doctorName,
    required double amount,
    required PaymentMethod method,
    String? methodDetail,
  }) async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      throw const AppException(
        'Please sign in to complete checkout.',
        type: AppErrorType.unauthorized,
      );
    }

    final invoice = await ref.read(paymentRepositoryProvider).processCheckout(
          patientId: patient.id,
          appointmentId: appointmentId,
          title: title,
          doctorName: doctorName,
          amount: amount,
          method: method,
          methodDetail: methodDetail,
        );
    final current = state.value ?? [];
    state = AsyncData([invoice, ...current]);
    return invoice;
  }

  Future<void> refresh() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) {
      state = const AsyncData([]);
      return;
    }
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(paymentRepositoryProvider).fetchInvoices(patient.id),
    );
  }
}
