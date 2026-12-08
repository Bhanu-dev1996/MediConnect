import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/mock/mock_appointment_repository.dart';
import 'package:mediconnect/data/mock/mock_auth_repository.dart';
import 'package:mediconnect/data/mock/mock_consultation_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/consultation/presentation/consultation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('toggles mute/camera and sends live chat message', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        authRepositoryProvider.overrideWithValue(
          MockAuthRepository(store, delay: Duration.zero),
        ),
        appointmentRepositoryProvider.overrideWithValue(
          MockAppointmentRepository(store, delay: Duration.zero),
        ),
        consultationRepositoryProvider.overrideWithValue(
          MockConsultationRepository(
            store,
            delay: Duration.zero,
            replyDelay: Duration.zero,
          ),
        ),
      ],
    );

    try {
      await container.read(authControllerProvider.future);
      await container.read(authControllerProvider.notifier).signInAsDemo();
      await container.read(appointmentsControllerProvider.future);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const ConsultationScreen(appointmentId: 'appt-001'),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.text('Dr. Elena Vance'), findsWidgets);
      expect(find.text('Mic Muted'), findsNothing);

      await tester.tap(find.byKey(const Key('toggleMuteButton')));
      await tester.pump();
      expect(find.text('Mic Muted'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('consultationChatInput')),
        'My blood pressure readings are normal.',
      );
      await tester.tap(find.byKey(const Key('consultationSendButton')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.text('My blood pressure readings are normal.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Got it, thank you for the update.'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      container.dispose();
    }
  });
}
