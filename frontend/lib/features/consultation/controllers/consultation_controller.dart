import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';

class ConsultationState {
  const ConsultationState({
    required this.messages,
    this.isMuted = false,
    this.isCameraOff = false,
    this.isSpeakerOn = true,
    this.isSending = false,
    this.elapsed = Duration.zero,
  });

  final List<ConsultationMessage> messages;
  final bool isMuted;
  final bool isCameraOff;
  final bool isSpeakerOn;
  final bool isSending;
  final Duration elapsed;

  ConsultationState copyWith({
    List<ConsultationMessage>? messages,
    bool? isMuted,
    bool? isCameraOff,
    bool? isSpeakerOn,
    bool? isSending,
    Duration? elapsed,
  }) {
    return ConsultationState(
      messages: messages ?? this.messages,
      isMuted: isMuted ?? this.isMuted,
      isCameraOff: isCameraOff ?? this.isCameraOff,
      isSpeakerOn: isSpeakerOn ?? this.isSpeakerOn,
      isSending: isSending ?? this.isSending,
      elapsed: elapsed ?? this.elapsed,
    );
  }
}

final consultationControllerProvider = AsyncNotifierProvider.family<
    ConsultationController, ConsultationState, String>(
  ConsultationController.new,
  isAutoDispose: true,
);

class ConsultationController extends AsyncNotifier<ConsultationState> {
  ConsultationController(this.appointmentId);

  final String appointmentId;
  Timer? _timer;

  @override
  Future<ConsultationState> build() async {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final current = state.value;
      if (current != null) {
        state = AsyncData(
          current.copyWith(
            elapsed: current.elapsed + const Duration(seconds: 1),
          ),
        );
      }
    });
    ref.onDispose(() => _timer?.cancel());

    final messages = await ref
        .read(consultationRepositoryProvider)
        .fetchMessages(appointmentId);
    return ConsultationState(messages: messages);
  }

  void toggleMute() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(isMuted: !current.isMuted));
  }

  void toggleCamera() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(isCameraOff: !current.isCameraOff));
  }

  void toggleSpeaker() {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(current.copyWith(isSpeakerOn: !current.isSpeakerOn));
  }

  Future<void> sendMessage({
    required String content,
    required String patientName,
    required String doctorName,
  }) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;

    final current = state.value;
    if (current == null) return;

    final repo = ref.read(consultationRepositoryProvider);
    state = AsyncData(current.copyWith(isSending: true));

    final sent = await repo.sendPatientMessage(
      appointmentId: appointmentId,
      patientName: patientName,
      content: trimmed,
    );

    final withPatientMsg = [...current.messages, sent];
    state = AsyncData(
      current.copyWith(messages: withPatientMsg, isSending: true),
    );

    final reply = await repo.generateDoctorReply(
      appointmentId: appointmentId,
      doctorName: doctorName,
      patientMessage: trimmed,
    );

    final latest = state.value;
    if (latest != null) {
      state = AsyncData(
        latest.copyWith(
          messages: [...withPatientMsg, reply],
          isSending: false,
        ),
      );
    }
  }
}
