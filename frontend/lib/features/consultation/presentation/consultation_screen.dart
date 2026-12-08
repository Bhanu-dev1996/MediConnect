import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/async_value_view.dart';
import 'package:mediconnect/core/widgets/empty_state_view.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/consultation_message.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/consultation/controllers/consultation_controller.dart';

class ConsultationScreen extends ConsumerStatefulWidget {
  const ConsultationScreen({
    super.key,
    required this.appointmentId,
  });

  final String appointmentId;

  @override
  ConsumerState<ConsultationScreen> createState() => _ConsultationScreenState();
}

class _ConsultationScreenState extends ConsumerState<ConsultationScreen> {
  final _messageController = TextEditingController();
  final _scrollController = ScrollController();

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendMessage({
    required String patientName,
    required String doctorName,
  }) async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _messageController.clear();

    await ref
        .read(consultationControllerProvider(widget.appointmentId).notifier)
        .sendMessage(
          content: text,
          patientName: patientName,
          doctorName: doctorName,
        );

    if (mounted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  void _showVisitSummarySheet(Appointment appointment) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Consultation Details',
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 12),
            Text('Clinician: ${appointment.doctorName} (${appointment.doctorSpecialty})'),
            const SizedBox(height: 6),
            Text('Scheduled: ${DateFormatters.dateTime(appointment.scheduledAt)}'),
            const SizedBox(height: 6),
            Text('Reason: ${appointment.reason}'),
            const SizedBox(height: 12),
            const Text(
              'Compliance Note: Live WebRTC SRTP/DTLS encryption and EHR charting are deferred to Phase 2.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final appointments = ref.watch(appointmentsControllerProvider).value ?? [];
    Appointment? appointment;
    for (final a in appointments) {
      if (a.id == widget.appointmentId) {
        appointment = a;
        break;
      }
    }

    if (appointment == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Consultation')),
        body: EmptyStateView(
          icon: Icons.videocam_off_outlined,
          title: 'Consultation not found',
          message: 'This appointment could not be located.',
          actionLabel: 'Back to Appointments',
          onAction: () => context.go('/appointments'),
        ),
      );
    }

    final appt = appointment;
    final consultAsync =
        ref.watch(consultationControllerProvider(widget.appointmentId));

    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.consultationStage,
        foregroundColor: Colors.white,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              appt.doctorName,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            Text(
              '${appt.doctorSpecialty} • Simulated Room',
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Visit Info',
            onPressed: () => _showVisitSummarySheet(appt),
            icon: const Icon(Icons.info_outline_rounded),
          ),
        ],
      ),
      body: AsyncValueView<ConsultationState>(
        value: consultAsync,
        loadingLabel: 'Connecting consultation room...',
        onRetry: () =>
            ref.invalidate(consultationControllerProvider(widget.appointmentId)),
        builder: (state) {
          final controller = ref.read(
            consultationControllerProvider(widget.appointmentId).notifier,
          );

          return Column(
            children: [
              // Simulated video feed & call controls
              Container(
                color: AppColors.consultationStage,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: StatusBadge(
                            label:
                                'Live Sim • ${DateFormatters.timer(state.elapsed)}',
                            tone: BadgeTone.success,
                            icon: Icons.lock_outline_rounded,
                          ),
                        ),
                        if (state.isMuted) ...[
                          const SizedBox(width: 8),
                          const StatusBadge(
                            label: 'Mic Muted',
                            tone: BadgeTone.warning,
                            icon: Icons.mic_off_rounded,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 150,
                      child: Stack(
                        children: [
                          Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              color: const Color(0xFF1A313D),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                CircleAvatar(
                                  radius: 28,
                                  backgroundColor: AppColors.primary,
                                  child: Text(
                                    appt.doctorName
                                        .replaceFirst('Dr. ', '')
                                        .substring(0, 2)
                                        .toUpperCase(),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  appt.doctorName,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const Text(
                                  'Simulated clinician video stream',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Container(
                              width: 78,
                              height: 58,
                              decoration: BoxDecoration(
                                color: state.isCameraOff
                                    ? Colors.black87
                                    : AppColors.secondary,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.white38),
                              ),
                              child: Center(
                                child: Icon(
                                  state.isCameraOff
                                      ? Icons.videocam_off_rounded
                                      : Icons.person_rounded,
                                  color: Colors.white,
                                  size: 24,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _CallControlButton(
                          key: const Key('toggleMuteButton'),
                          icon: state.isMuted
                              ? Icons.mic_off_rounded
                              : Icons.mic_rounded,
                          label: state.isMuted ? 'Unmute' : 'Mute',
                          isActive: !state.isMuted,
                          onTap: controller.toggleMute,
                        ),
                        _CallControlButton(
                          key: const Key('toggleCameraButton'),
                          icon: state.isCameraOff
                              ? Icons.videocam_off_rounded
                              : Icons.videocam_rounded,
                          label: state.isCameraOff ? 'Cam Off' : 'Cam On',
                          isActive: !state.isCameraOff,
                          onTap: controller.toggleCamera,
                        ),
                        _CallControlButton(
                          key: const Key('toggleSpeakerButton'),
                          icon: state.isSpeakerOn
                              ? Icons.volume_up_rounded
                              : Icons.volume_off_rounded,
                          label: state.isSpeakerOn ? 'Speaker' : 'Earpiece',
                          isActive: state.isSpeakerOn,
                          onTap: controller.toggleSpeaker,
                        ),
                        _CallControlButton(
                          key: const Key('endCallButton'),
                          icon: Icons.call_end_rounded,
                          label: 'End',
                          isDestructive: true,
                          onTap: () => context.pop(),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.all(16),
                  itemCount: state.messages.length,
                  itemBuilder: (context, index) {
                    return _MessageBubble(message: state.messages[index]);
                  },
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          key: const Key('consultationChatInput'),
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendMessage(
                            patientName: patient?.fullName ?? 'Patient',
                            doctorName: appt.doctorName,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Message your doctor...',
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        key: const Key('consultationSendButton'),
                        onPressed: state.isSending
                            ? null
                            : () => _sendMessage(
                                  patientName: patient?.fullName ?? 'Patient',
                                  doctorName: appt.doctorName,
                                ),
                        icon: const Icon(Icons.send_rounded),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CallControlButton extends StatelessWidget {
  const _CallControlButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.isActive = true,
    this.isDestructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool isActive;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final bg = isDestructive
        ? AppColors.error
        : (isActive ? Colors.white24 : Colors.white10);

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 22,
              backgroundColor: bg,
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({required this.message});

  final ConsultationMessage message;

  @override
  Widget build(BuildContext context) {
    if (message.sender == MessageSender.system) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.border.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              message.content,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      );
    }

    final isPatient = message.sender == MessageSender.patient;
    return Align(
      alignment: isPatient ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: const BoxConstraints(maxWidth: 300),
        decoration: BoxDecoration(
          color: isPatient ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: isPatient ? null : Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              message.content,
              style: TextStyle(
                color: isPatient ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              DateFormatters.time(message.sentAt),
              style: TextStyle(
                fontSize: 10,
                color: isPatient ? Colors.white70 : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
