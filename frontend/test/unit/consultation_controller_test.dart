import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mediconnect/data/mock/mock_consultation_repository.dart';
import 'package:mediconnect/data/mock/seed_data.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';
import 'package:mediconnect/features/consultation/controllers/consultation_controller.dart';

void main() {
  test('toggles media controls and receives simulated doctor reply', () async {
    final store = MockDataStore.seeded();
    final container = ProviderContainer(
      overrides: [
        mockDataStoreProvider.overrideWithValue(store),
        consultationRepositoryProvider.overrideWithValue(
          MockConsultationRepository(
            store,
            delay: Duration.zero,
            replyDelay: Duration.zero,
          ),
        ),
      ],
    );
    addTearDown(container.dispose);

    final initial = await container
        .read(consultationControllerProvider('appt-001').future);
    expect(initial.messages.length, 2);
    expect(initial.isMuted, isFalse);

    final controller = container
        .read(consultationControllerProvider('appt-001').notifier);
    controller.toggleMute();
    controller.toggleCamera();
    controller.toggleSpeaker();

    final toggled =
        container.read(consultationControllerProvider('appt-001')).value!;
    expect(toggled.isMuted, isTrue);
    expect(toggled.isCameraOff, isTrue);
    expect(toggled.isSpeakerOn, isFalse);

    await controller.sendMessage(
      content: 'Can we check my atorvastatin refill?',
      patientName: 'Alex Morgan',
      doctorName: 'Dr. Elena Vance',
    );

    final afterSend =
        container.read(consultationControllerProvider('appt-001')).value!;
    expect(afterSend.messages.length, 4);
    expect(afterSend.messages[2].sender, MessageSender.patient);
    expect(afterSend.messages[3].sender, MessageSender.doctor);
    expect(afterSend.messages[3].content, contains('medication'));
  });
}
