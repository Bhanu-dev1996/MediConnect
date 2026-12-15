import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/appointment.dart';
import 'package:mediconnect/domain/models/doctor.dart';
import 'package:mediconnect/features/appointments/controllers/appointments_controller.dart';
import 'package:mediconnect/features/appointments/presentation/booking_flow_widgets.dart';
import 'package:mediconnect/features/doctors/controllers/doctor_discovery_controller.dart';

enum VideoConsultView {
  hub,
  onlineDoctors,
  setup,
  devicePreview,
  waitingRoom,
  history,
}

final _videoDoctorsProvider = FutureProvider<List<Doctor>>(
  (ref) async {
    final all = await ref.read(doctorRepositoryProvider).fetchDoctors();
    return all.where((d) => d.supportsTelehealth).toList();
  },
  retry: (_, _) => null,
);

class VideoConsultationFlowScreen extends ConsumerStatefulWidget {
  const VideoConsultationFlowScreen({
    super.key,
    this.initialView = VideoConsultView.hub,
    this.initialAppointmentId,
  });

  final VideoConsultView initialView;
  final String? initialAppointmentId;

  @override
  ConsumerState<VideoConsultationFlowScreen> createState() =>
      _VideoConsultationFlowScreenState();
}

class _VideoConsultationFlowScreenState
    extends ConsumerState<VideoConsultationFlowScreen> {
  final _doctorSearchController = TextEditingController();
  final _historySearchController = TextEditingController();

  late VideoConsultView _view;
  String _specialtyFilter = 'All Video Doctors';
  String _historyFilter = 'All';

  Appointment? _selectedAppointment;
  Doctor? _selectedDoctor;

  bool _cameraReady = true;
  bool _micReady = true;
  bool _previewCamOn = true;
  bool _previewMicOn = true;
  String? _permissionIssue; // 'camera' | 'mic' | null

  @override
  void initState() {
    super.initState();
    _view = widget.initialView;
  }

  @override
  void dispose() {
    _doctorSearchController.dispose();
    _historySearchController.dispose();
    super.dispose();
  }

  void _syncInitialSelection(
    List<Appointment> appointments,
    List<Doctor> doctors,
  ) {
    if (_selectedAppointment == null && widget.initialAppointmentId != null) {
      _selectedAppointment = appointments
          .where((a) => a.id == widget.initialAppointmentId)
          .firstOrNull;
    }
    if (_selectedDoctor == null && doctors.isNotEmpty) {
      if (_selectedAppointment != null) {
        _selectedDoctor = doctors
                .where((d) => d.id == _selectedAppointment!.doctorId)
                .firstOrNull ??
            doctors.first;
      } else {
        _selectedDoctor = doctors.first;
      }
    }
  }

  void _goBack() {
    switch (_view) {
      case VideoConsultView.hub:
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        } else {
          context.go('/home');
        }
      case VideoConsultView.onlineDoctors:
      case VideoConsultView.history:
        setState(() => _view = VideoConsultView.hub);
      case VideoConsultView.setup:
        setState(() {
          _permissionIssue = null;
          _view = _selectedAppointment != null
              ? VideoConsultView.hub
              : VideoConsultView.onlineDoctors;
        });
      case VideoConsultView.devicePreview:
        setState(() {
          _permissionIssue = null;
          _view = VideoConsultView.setup;
        });
      case VideoConsultView.waitingRoom:
        setState(() => _view = VideoConsultView.devicePreview);
    }
  }

  String _referenceFor(Appointment? appt, Doctor? doc) {
    final raw = (appt?.id ?? doc?.id ?? 'demo-001')
        .replaceAll(RegExp(r'[^a-zA-Z0-9]'), '')
        .toUpperCase();
    final suffix =
        raw.length >= 4 ? raw.substring(raw.length - 4) : raw.padLeft(4, '0');
    return 'HLR-VID-$suffix';
  }

  Future<void> _enterLiveConsultation(
    Appointment? upcomingVideoVisit,
    Doctor? doctor,
  ) async {
    if (!_cameraReady) {
      setState(() => _permissionIssue = 'camera');
      return;
    }
    if (!_micReady) {
      setState(() => _permissionIssue = 'mic');
      return;
    }

    if (upcomingVideoVisit != null) {
      context.push('/consultation/${upcomingVideoVisit.id}');
      return;
    }

    // Create a simulated upcoming video appointment if entering from Online Doctors
    if (doctor == null) return;
    final slot = doctor.availableSlots.isNotEmpty
        ? doctor.availableSlots.first
        : DateTime.now().add(const Duration(minutes: 15));
    try {
      final created = await ref
          .read(appointmentsControllerProvider.notifier)
          .bookAppointment(
            doctorId: doctor.id,
            scheduledAt: slot,
            visitType: VisitType.video,
            reason: 'Simulated Video Consultation',
          );
      if (!mounted) return;
      context.push('/consultation/${created.id}');
    } catch (_) {
      if (!mounted) return;
      context.go('/appointments');
    }
  }

  @override
  Widget build(BuildContext context) {
    final appointments = ref.watch(appointmentsControllerProvider).value ?? [];
    final doctorsAsync = ref.watch(_videoDoctorsProvider);
    final videoDoctors = doctorsAsync.value ?? const <Doctor>[];

    _syncInitialSelection(appointments, videoDoctors);

    final videoAppointments = appointments
        .where((a) => a.visitType == VisitType.video)
        .toList();
    final upcomingVideo = videoAppointments
        .where((a) => a.isUpcoming)
        .firstOrNull;
    final pastVideos = videoAppointments
        .where((a) => !a.isUpcoming)
        .toList();

    final activeAppointment = _selectedAppointment ?? upcomingVideo;
    final activeDoctor = _selectedDoctor ??
        (videoDoctors.isNotEmpty ? videoDoctors.first : null);

    return PopScope(
      canPop: _view == VideoConsultView.hub,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goBack();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(context),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: _permissionIssue != null
                        ? _buildPermissionState(context)
                        : switch (_view) {
                            VideoConsultView.hub => _buildHub(
                                context,
                                upcomingVideo: upcomingVideo,
                                pastVideos: pastVideos,
                                doctors: videoDoctors,
                              ),
                            VideoConsultView.onlineDoctors =>
                              _buildOnlineDoctors(
                                context,
                                doctorsAsync: doctorsAsync,
                              ),
                            VideoConsultView.setup => _buildSetup(
                                context,
                                appointment: activeAppointment,
                                doctor: activeDoctor,
                              ),
                            VideoConsultView.devicePreview =>
                              _buildDevicePreview(context),
                            VideoConsultView.waitingRoom =>
                              _buildWaitingRoom(
                                context,
                                appointment: activeAppointment,
                                doctor: activeDoctor,
                              ),
                            VideoConsultView.history => _buildHistory(
                                context,
                                videoAppointments: videoAppointments,
                              ),
                          },
                  ),
                ),
              ),
              if (_permissionIssue == null)
                _buildBottomBar(
                  context,
                  appointment: activeAppointment,
                  doctor: activeDoctor,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final textTheme = Theme.of(context).textTheme;

    if (_view == VideoConsultView.waitingRoom) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            InkWell(
              onTap: _goBack,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : AppColors.primaryContainer,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.arrow_back_rounded, size: 14, color: primaryColor),
                    const SizedBox(width: 4),
                    Text(
                      'Simulated Waiting Room',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                const Icon(
                  Icons.circle,
                  size: 8,
                  color: AppColors.success,
                ),
                const SizedBox(width: 5),
                Text(
                  'Connected',
                  style: textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.success : AppColors.successText,
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    final title = switch (_view) {
      VideoConsultView.hub => 'Video Consultation',
      VideoConsultView.onlineDoctors => 'Online Doctors',
      VideoConsultView.setup => 'Consultation Setup',
      VideoConsultView.devicePreview => 'Device Preview',
      VideoConsultView.waitingRoom => 'Virtual Waiting Room',
      VideoConsultView.history => 'Consultation History',
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          InkWell(
            key: const Key('videoConsultBackButton'),
            onTap: _goBack,
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: const Icon(Icons.arrow_back_rounded, size: 18),
            ),
          ),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          if (_view == VideoConsultView.hub)
            InkWell(
              key: const Key('videoConsultHistoryButton'),
              onTap: () => setState(() => _view = VideoConsultView.history),
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: const Icon(LucideIcons.history, size: 18),
              ),
            )
          else
            const SizedBox(width: 38),
        ],
      ),
    );
  }

  Widget _buildHub(
    BuildContext context, {
    required Appointment? upcomingVideo,
    required List<Appointment> pastVideos,
    required List<Doctor> doctors,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        // Hero Card
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Stack(
                  alignment: Alignment.topLeft,
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.asset(
                        'assets/images/welcome_doctor.jpg',
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Icon(
                          LucideIcons.video,
                          size: 42,
                          color: primaryColor,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        'Simulation-Only Telehealth',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          color:
                              isDark ? AppColors.darkBackground : Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Expert care, wherever you are.',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Connect with verified clinicians from home through Healora's simulated video consultations.",
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('findVideoDoctorsButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor:
                      isDark ? AppColors.darkBackground : Colors.white,
                ),
                onPressed: () =>
                    setState(() => _view = VideoConsultView.onlineDoctors),
                icon: const Icon(LucideIcons.search, size: 17),
                label: const Text('Find Video Consultation Doctors'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),

        // Upcoming Video Visit
        Text(
          'Upcoming Video Visit',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: upcomingVideo != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3E3A)
                                : AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            DateFormatters.dateTime(upcomingVideo.scheduledAt),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: primaryColor,
                            ),
                          ),
                        ),
                        Text(
                          _referenceFor(upcomingVideo, null),
                          style: textTheme.labelSmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 21,
                          backgroundColor: isDark
                              ? const Color(0xFF0E3E3A)
                              : AppColors.primaryContainer,
                          child: Icon(
                            LucideIcons.stethoscope,
                            size: 18,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                upcomingVideo.doctorName,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${upcomingVideo.doctorSpecialty} • Video Visit',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      key: const Key('prepareConsultationButton'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 44),
                        backgroundColor: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                        foregroundColor: primaryColor,
                      ),
                      onPressed: () {
                        setState(() {
                          _selectedAppointment = upcomingVideo;
                          _selectedDoctor = doctors
                                  .where((d) => d.id == upcomingVideo.doctorId)
                                  .firstOrNull ??
                              _selectedDoctor;
                          _view = VideoConsultView.setup;
                        });
                      },
                      icon: const Icon(LucideIcons.video, size: 17),
                      label: const Text('Prepare for Consultation'),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'No upcoming video visits scheduled.',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pick an online clinician or book a telehealth slot to start a simulated room.',
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 20),

        // How It Works
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'How It Works',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const _HowItWorksStep(
                number: '1',
                text:
                    'Choose an online clinician or join your scheduled video appointment.',
              ),
              const SizedBox(height: 10),
              const _HowItWorksStep(
                number: '2',
                text:
                    'Verify your camera, microphone, and network before entering the call.',
              ),
              const SizedBox(height: 10),
              const _HowItWorksStep(
                number: '3',
                text:
                    'Wait briefly in the virtual lobby and start your simulated consultation.',
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const BookingInfoBanner.mint(
          icon: LucideIcons.info,
          title: 'Simulated Telehealth Info',
          text:
              'Audio, video & clinician chat are simulated locally for portfolio demonstration.',
        ),
        const SizedBox(height: 20),

        // Previous Consultations
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                'Previous Consultations',
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () =>
                  setState(() => _view = VideoConsultView.history),
              child: Text('View All', style: TextStyle(color: primaryColor)),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (pastVideos.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              'Completed simulated consultations will appear here.',
              style: textTheme.bodySmall?.copyWith(color: subtleText),
            ),
          )
        else
          for (final item in pastVideos.take(2))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => setState(() => _view = VideoConsultView.history),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                        child: Icon(
                          LucideIcons.video,
                          size: 16,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.doctorName,
                              style: textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${item.doctorSpecialty} • ${DateFormatters.shortDate(item.scheduledAt)}',
                              style: textTheme.labelSmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: subtleText),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildOnlineDoctors(
    BuildContext context, {
    required AsyncValue<List<Doctor>> doctorsAsync,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        TextField(
          key: const Key('onlineDoctorsSearchField'),
          controller: _doctorSearchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search online doctors by name or specialty',
            prefixIcon: Icon(LucideIcons.search, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        doctorsAsync.when(
          loading: () => const BookingDoctorsLoadingSkeleton(),
          error: (_, _) => BookingDoctorsEmptyState(
            onReset: () => ref.invalidate(_videoDoctorsProvider),
          ),
          data: (doctors) {
            final chipLabels = <String>{
              'All Video Doctors',
              for (final d in doctors) d.specialty,
            }.toList();

            final q = _doctorSearchController.text.trim().toLowerCase();
            final filtered = doctors.where((d) {
              if (_specialtyFilter != 'All Video Doctors' &&
                  d.specialty.toLowerCase() != _specialtyFilter.toLowerCase()) {
                return false;
              }
              if (q.isNotEmpty) {
                return d.fullName.toLowerCase().contains(q) ||
                    d.specialty.toLowerCase().contains(q);
              }
              return true;
            }).toList();

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final label in chipLabels)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(label),
                            selected: _specialtyFilter == label,
                            onSelected: (_) =>
                                setState(() => _specialtyFilter = label),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  BookingDoctorsEmptyState(
                    onReset: () {
                      _doctorSearchController.clear();
                      setState(() => _specialtyFilter = 'All Video Doctors');
                    },
                  )
                else
                  for (final doc in filtered)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 22,
                                  backgroundColor: Color(doc.accentHex)
                                      .withValues(alpha: 0.14),
                                  child: Text(
                                    doc.initials,
                                    style: TextStyle(
                                      color: Color(doc.accentHex),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        doc.fullName,
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${doc.specialty} • Online Telehealth',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF143524)
                                        : AppColors.successBg,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    DateFormatters.currency(
                                      doc.consultationFee,
                                    ),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? AppColors.success
                                          : AppColors.successText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        context.push('/doctors/${doc.id}'),
                                    style: OutlinedButton.styleFrom(
                                      minimumSize: const Size(0, 40),
                                    ),
                                    child: const Text('View Profile'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: () => context.push(
                                      '/doctors/${doc.id}/book?visitType=video',
                                    ),
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(0, 40),
                                      backgroundColor: primaryColor,
                                      foregroundColor: isDark
                                          ? AppColors.darkBackground
                                          : Colors.white,
                                    ),
                                    child: const Text('Book Video Appointment'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _buildSetup(
    BuildContext context, {
    required Appointment? appointment,
    required Doctor? doctor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        if (doctor != null)
          DoctorMiniSummaryCard(
            doctor: doctor,
            caption: appointment != null
                ? 'Scheduled: ${DateFormatters.dateTime(appointment.scheduledAt)}'
                : 'Simulated Video Consultation',
          ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pre-Call Device & Network Check',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              _DeviceStatusRow(
                icon: LucideIcons.video,
                label: 'Camera Hardware',
                statusText: _cameraReady ? 'Ready' : 'Blocked',
                isOk: _cameraReady,
                onTap: () => setState(() => _cameraReady = !_cameraReady),
              ),
              const SizedBox(height: 10),
              _DeviceStatusRow(
                icon: LucideIcons.mic,
                label: 'Microphone Permission',
                statusText: _micReady ? 'Ready' : 'Blocked',
                isOk: _micReady,
                onTap: () => setState(() => _micReady = !_micReady),
              ),
              const SizedBox(height: 10),
              const _DeviceStatusRow(
                icon: LucideIcons.wifi,
                label: 'Network Connection',
                statusText: 'Strong',
                isOk: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Preparation Checklist',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              for (final item in const [
                'Find a quiet, well-lit spot for your call.',
                'Keep recent lab reports or prescriptions nearby.',
                'Join the virtual waiting room a few minutes early.',
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.check_circle_outline_rounded,
                        size: 16,
                        color: primaryColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          item,
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDevicePreview(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      children: [
        Container(
          height: 270,
          decoration: BoxDecoration(
            color: AppColors.consultationStage,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor),
          ),
          clipBehavior: Clip.antiAlias,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (_previewCamOn)
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CircleAvatar(
                        radius: 44,
                        backgroundColor: primaryColor.withValues(alpha: 0.25),
                        child: Icon(
                          LucideIcons.user,
                          size: 42,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 10),
                      const Text(
                        'Self-View Simulation Active',
                        style: TextStyle(
                          color: Colors.white70,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.videocam_off_rounded,
                        size: 42,
                        color: Colors.white54,
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Camera Paused',
                        style: TextStyle(color: Colors.white60),
                      ),
                    ],
                  ),
                ),
              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'Local Preview (Demo)',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                bottom: 14,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _PreviewCircleToggle(
                      icon: _previewMicOn
                          ? LucideIcons.mic
                          : LucideIcons.micOff,
                      active: _previewMicOn,
                      onTap: () =>
                          setState(() => _previewMicOn = !_previewMicOn),
                    ),
                    const SizedBox(width: 14),
                    _PreviewCircleToggle(
                      icon: _previewCamOn
                          ? LucideIcons.video
                          : LucideIcons.videoOff,
                      active: _previewCamOn,
                      onTap: () =>
                          setState(() => _previewCamOn = !_previewCamOn),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Camera & Microphone',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _previewCamOn && _previewMicOn ? 'Ready' : 'Muted',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Your preview video and audio controls are ready. You can mute or turn off camera anytime during the call.',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWaitingRoom(
    BuildContext context, {
    required Appointment? appointment,
    required Doctor? doctor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(22, 32, 22, 28),
      children: [
        Center(
          child: Container(
            width: 104,
            height: 104,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : AppColors.primaryContainer,
              border: Border.all(
                color: primaryColor.withValues(alpha: 0.35),
                width: 6,
              ),
            ),
            child: Center(
              child: Text(
                doctor?.initials ?? 'DR',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  color: primaryColor,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 22),
        Text(
          'Waiting for your consultation',
          textAlign: TextAlign.center,
          style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          '${doctor?.fullName ?? "Your clinician"} will join the simulated room shortly. Keep this screen open.',
          textAlign: TextAlign.center,
          style: textTheme.bodyMedium?.copyWith(color: subtleText),
        ),
        const SizedBox(height: 26),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor),
          ),
          child: Column(
            children: [
              _LobbyRow(
                label: 'Scheduled Slot',
                value: appointment != null
                    ? DateFormatters.dateTime(appointment.scheduledAt)
                    : 'Immediate Demo Slot',
              ),
              const SizedBox(height: 10),
              _LobbyRow(
                label: 'Reference',
                value: _referenceFor(appointment, doctor),
              ),
              const SizedBox(height: 10),
              _LobbyRow(
                label: 'Connection',
                value: 'Encrypted Demo Channel',
                valueColor: primaryColor,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHistory(
    BuildContext context, {
    required List<Appointment> videoAppointments,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final q = _historySearchController.text.trim().toLowerCase();
    final filtered = videoAppointments.where((a) {
      if (_historyFilter == 'Upcoming' && !a.isUpcoming) return false;
      if (_historyFilter == 'Completed' &&
          a.status != AppointmentStatus.completed) {
        return false;
      }
      if (_historyFilter == 'Cancelled' &&
          a.status != AppointmentStatus.cancelled) {
        return false;
      }
      if (q.isNotEmpty) {
        return a.doctorName.toLowerCase().contains(q) ||
            a.doctorSpecialty.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
      children: [
        TextField(
          controller: _historySearchController,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: 'Search consultations by doctor or specialty',
            prefixIcon: Icon(LucideIcons.search, size: 18),
          ),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final f in const ['All', 'Upcoming', 'Completed', 'Cancelled'])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(f),
                    selected: _historyFilter == f,
                    onSelected: (_) => setState(() => _historyFilter = f),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: isDark
                      ? const Color(0xFF0E3E3A)
                      : AppColors.primaryContainer,
                  child: Icon(
                    LucideIcons.videoOff,
                    size: 26,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'No consultations yet',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'You have no video consultations matching this filter.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(160, 44),
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () =>
                      setState(() => _view = VideoConsultView.onlineDoctors),
                  child: const Text('Find Video Doctors'),
                ),
              ],
            ),
          )
        else
          for (final appt in filtered)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  if (appt.isUpcoming) {
                    setState(() {
                      _selectedAppointment = appt;
                      _view = VideoConsultView.setup;
                    });
                  } else {
                    showModalBottomSheet<void>(
                      context: context,
                      showDragHandle: true,
                      isScrollControlled: true,
                      builder: (sheetCtx) {
                        return SafeArea(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Center(
                                  child: CircleAvatar(
                                    radius: 26,
                                    backgroundColor: isDark
                                        ? const Color(0xFF0E3E3A)
                                        : AppColors.primaryContainer,
                                    child: Icon(
                                      LucideIcons.videoOff,
                                      color: primaryColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Consultation has ended',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(sheetCtx)
                                      .textTheme
                                      .titleLarge
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'This simulated video consultation (${_referenceFor(appt, null)}) is closed and can no longer be rejoined.',
                                  textAlign: TextAlign.center,
                                  style: Theme.of(sheetCtx)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: subtleText),
                                ),
                                const SizedBox(height: 18),
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: primaryColor,
                                    foregroundColor: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                  ),
                                  onPressed: () {
                                    Navigator.of(sheetCtx).pop();
                                    context.push('/consultation/${appt.id}');
                                  },
                                  child: const Text('View Consultation Summary'),
                                ),
                                const SizedBox(height: 8),
                                OutlinedButton(
                                  onPressed: () {
                                    Navigator.of(sheetCtx).pop();
                                    setState(() => _view = VideoConsultView.hub);
                                  },
                                  child: const Text('Back to Video Home'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: surfaceColor,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: borderColor),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                        child: Icon(
                          LucideIcons.video,
                          size: 18,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appt.status.label,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: appt.status == AppointmentStatus.cancelled
                                    ? AppColors.error
                                    : primaryColor,
                              ),
                            ),
                            Text(
                              appt.doctorName,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${appt.doctorSpecialty} • ${DateFormatters.dateTime(appt.scheduledAt)}',
                              style: textTheme.labelSmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: subtleText),
                    ],
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _buildPermissionState(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isCamera = _permissionIssue == 'camera';

    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor:
                isDark ? const Color(0xFF3E181B) : AppColors.errorBg,
            child: Icon(
              isCamera ? LucideIcons.videoOff : LucideIcons.micOff,
              size: 28,
              color: AppColors.error,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            isCamera ? 'Camera access needed' : 'Microphone access needed',
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            isCamera
                ? 'Enable camera permission to share video during your simulated telehealth visit.'
                : 'Enable microphone permission so clinicians can hear you during the consultation.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: isDark ? AppColors.darkBackground : Colors.white,
              ),
              onPressed: () {
                setState(() {
                  _cameraReady = true;
                  _micReady = true;
                  _permissionIssue = null;
                  _view = VideoConsultView.devicePreview;
                });
              },
              child: const Text('Return to Device Preview'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => setState(() {
                _previewCamOn = false;
                _cameraReady = true;
                _micReady = true;
                _permissionIssue = null;
                _view = VideoConsultView.devicePreview;
              }),
              child: const Text('Enable Audio-Only & Retry Preview'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(
    BuildContext context, {
    required Appointment? appointment,
    required Doctor? doctor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final fg = isDark ? AppColors.darkBackground : Colors.white;

    switch (_view) {
      case VideoConsultView.setup:
        return BookingPinnedBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              OutlinedButton.icon(
                key: const Key('testCameraMicButton'),
                onPressed: () =>
                    setState(() => _view = VideoConsultView.devicePreview),
                icon: const Icon(LucideIcons.video, size: 17),
                label: const Text('Test Camera & Microphone'),
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const Key('joinWaitingRoomButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: fg,
                ),
                onPressed: () {
                  if (!_cameraReady) {
                    setState(() => _permissionIssue = 'camera');
                  } else if (!_micReady) {
                    setState(() => _permissionIssue = 'mic');
                  } else {
                    setState(() => _view = VideoConsultView.waitingRoom);
                  }
                },
                child: const Text('Join Waiting Room →'),
              ),
            ],
          ),
        );
      case VideoConsultView.devicePreview:
        return BookingPinnedBottomBar(
          child: FilledButton(
            key: const Key('continueToWaitingRoomButton'),
            style: FilledButton.styleFrom(
              backgroundColor: primaryColor,
              foregroundColor: fg,
            ),
            onPressed: () {
              if (!_cameraReady) {
                setState(() => _permissionIssue = 'camera');
              } else if (!_micReady) {
                setState(() => _permissionIssue = 'mic');
              } else {
                setState(() => _view = VideoConsultView.waitingRoom);
              }
            },
            child: const Text('Continue to Waiting Room →'),
          ),
        );
      case VideoConsultView.waitingRoom:
        return BookingPinnedBottomBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton(
                key: const Key('enterVirtualRoomButton'),
                style: FilledButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: fg,
                ),
                onPressed: () => _enterLiveConsultation(appointment, doctor),
                child: const Text('Join Consultation Now'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _goBack,
                child: const Text('Leave Waiting Room'),
              ),
            ],
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

class _HowItWorksStep extends StatelessWidget {
  const _HowItWorksStep({
    required this.number,
    required this.text,
  });

  final String number;
  final String text;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            number,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: primaryColor,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _DeviceStatusRow extends StatelessWidget {
  const _DeviceStatusRow({
    required this.icon,
    required this.label,
    required this.statusText,
    required this.isOk,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String statusText;
  final bool isOk;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: isOk ? AppColors.primary : AppColors.error,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
            decoration: BoxDecoration(
              color: isOk
                  ? (isDark ? const Color(0xFF143524) : AppColors.successBg)
                  : (isDark ? const Color(0xFF3E181B) : AppColors.errorBg),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              statusText,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: isOk
                    ? (isDark ? AppColors.success : AppColors.successText)
                    : AppColors.error,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewCircleToggle extends StatelessWidget {
  const _PreviewCircleToggle({
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: CircleAvatar(
        radius: 22,
        backgroundColor: active ? Colors.white24 : AppColors.error,
        child: Icon(icon, color: Colors.white, size: 19),
      ),
    );
  }
}

class _LobbyRow extends StatelessWidget {
  const _LobbyRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: subtleText),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
