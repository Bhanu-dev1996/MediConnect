import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_medication_repository.dart';
import 'package:mediconnect/data/mock/mock_notification_repository.dart';
import 'package:mediconnect/data/mock/mock_payment_repository.dart';
import 'package:mediconnect/data/mock/mock_support_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/payment_invoice.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/medications/controllers/medications_controller.dart';
import 'package:mediconnect/features/notifications/controllers/notifications_controller.dart';
import 'package:mediconnect/features/payments/controllers/payments_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('medications, notifications, payments, and support controllers operate',
      () async {
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        medicationRepositoryProvider.overrideWithValue(
          MockMedicationRepository(store, delay: Duration.zero),
        ),
        notificationRepositoryProvider.overrideWithValue(
          MockNotificationRepository(store, delay: Duration.zero),
        ),
        paymentRepositoryProvider.overrideWithValue(
          MockPaymentRepository(store, delay: Duration.zero),
        ),
        supportRepositoryProvider.overrideWithValue(
          MockSupportRepository(store, delay: Duration.zero),
        ),
      ],
    );
    addTearDown(container.dispose);

    await container.read(authControllerProvider.future);
    await container.read(authControllerProvider.notifier).signInAsDemo();

    // Medications
    final meds = await container.read(medicationsControllerProvider.future);
    expect(meds.length, 3);
    await container
        .read(medicationsControllerProvider.notifier)
        .toggleTakenToday('med-002');
    final updatedMeds = container.read(medicationsControllerProvider).value!;
    expect(updatedMeds.firstWhere((m) => m.id == 'med-002').takenToday, isTrue);

    // Notifications
    await container.read(notificationsControllerProvider.future);
    expect(container.read(unreadNotificationsCountProvider), 2);
    await container
        .read(notificationsControllerProvider.notifier)
        .markAllAsRead();
    expect(container.read(unreadNotificationsCountProvider), 0);

    // Payments
    final initialInvoices =
        await container.read(paymentsControllerProvider.future);
    expect(initialInvoices.length, 2);
    final newInvoice = await container
        .read(paymentsControllerProvider.notifier)
        .processCheckout(
          appointmentId: 'appt-999',
          title: 'Dermatology Video Consultation',
          doctorName: 'Dr. Priya Nair',
          amount: 125,
          method: PaymentMethod.upi,
        );
    expect(newInvoice.status, PaymentStatus.paid);
    expect(container.read(paymentsControllerProvider).value!.length, 3);

    // Support
    final supportRepo = container.read(supportRepositoryProvider);
    final faqs = await supportRepo.fetchFaqs();
    expect(faqs.length, 5);
    final ticket = await supportRepo.submitTicket(
      subject: 'Invoice copy',
      category: 'Billing',
      message: 'Please send a copy of my latest consultation invoice.',
    );
    expect(ticket.id, startsWith('SUP-'));
  });
}
