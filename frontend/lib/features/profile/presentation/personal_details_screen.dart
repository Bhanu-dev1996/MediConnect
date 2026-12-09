import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PersonalDetailsScreen extends ConsumerStatefulWidget {
  const PersonalDetailsScreen({super.key});

  @override
  ConsumerState<PersonalDetailsScreen> createState() =>
      _PersonalDetailsScreenState();
}

class _PersonalDetailsScreenState extends ConsumerState<PersonalDetailsScreen> {
  final _imagePicker = ImagePicker();
  String _preferredContact = 'Email';
  bool _isUploadingPhoto = false;
  Uint8List? _pendingBytes;

  @override
  void initState() {
    super.initState();
    _loadPreferredContact();
  }

  Future<void> _loadPreferredContact() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString('healora_preferred_contact_${patient.id}');
    if (saved != null && mounted) {
      setState(() => _preferredContact = saved);
    }
  }

  Future<void> _updatePreferredContact(String value, String userId) async {
    setState(() => _preferredContact = value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('healora_preferred_contact_$userId', value);
  }

  Future<void> _openEditProfile() async {
    await context.push('/profile/edit');
    await _loadPreferredContact();
  }

  int _computeAge(DateTime dob) {
    final now = DateTime.now();
    var age = now.year - dob.year;
    if (now.month < dob.month ||
        (now.month == dob.month && now.day < dob.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  Future<void> _openPhotoOptions(Patient patient) async {
    final hasPhoto =
        _pendingBytes != null || (patient.avatarUrl?.isNotEmpty ?? false);
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Profile Photo',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const Icon(LucideIcons.image),
                title: const Text('Choose from Gallery'),
                onTap: () => Navigator.of(sheetCtx).pop('gallery'),
              ),
              ListTile(
                leading: const Icon(LucideIcons.camera),
                title: const Text('Take a Photo'),
                onTap: () => Navigator.of(sheetCtx).pop('camera'),
              ),
              if (hasPhoto)
                ListTile(
                  leading: const Icon(
                    LucideIcons.trash2,
                    color: AppColors.error,
                  ),
                  title: const Text('Remove Photo'),
                  onTap: () => Navigator.of(sheetCtx).pop('remove'),
                ),
            ],
          ),
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'gallery') {
      await _pickAndUploadPhoto(ImageSource.gallery);
    } else if (action == 'camera') {
      await _pickAndUploadPhoto(ImageSource.camera);
    } else if (action == 'remove') {
      await _removePhoto();
    }
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 80,
      );
      if (picked == null || !mounted) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty || bytes.length > 2 * 1024 * 1024) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please choose an image smaller than 2 MB.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
      setState(() {
        _pendingBytes = bytes;
        _isUploadingPhoto = true;
      });
      await ref.read(authControllerProvider.notifier).uploadProfileAvatar(
            bytes: bytes,
            filename: picked.name.isNotEmpty ? picked.name : 'avatar.jpg',
          );
      if (!mounted) return;
      setState(() {
        _pendingBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated.')),
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _pendingBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message ?? 'Unable to access camera or gallery.'),
          backgroundColor: AppColors.error,
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _pendingBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _isUploadingPhoto = true);
    try {
      await ref.read(authControllerProvider.notifier).removeProfileAvatar();
      if (!mounted) return;
      setState(() {
        _pendingBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo removed.')),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _showPreferredContactPicker(String userId) async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (sheetCtx) {
        final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Preferred Contact Method',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                for (final method in const ['Email', 'Phone'])
                  ListTile(
                    leading: Icon(
                      method == 'Email' ? LucideIcons.mail : LucideIcons.phone,
                      color: primaryColor,
                    ),
                    title: Text(method),
                    trailing: _preferredContact == method
                        ? Icon(Icons.check_rounded, color: primaryColor)
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(method),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      await _updatePreferredContact(chosen, userId);
    }
  }

  void _showChangeEmailInfo(Patient patient) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Registered Email'),
        content: Text(
          'Your account is linked to ${patient.email}. To protect your medical records, please contact Healora Support to verify and migrate to a new primary email address.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.push('/support');
            },
            child: const Text('Contact Support'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final patient = authState.value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    if (authState.isLoading && patient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Personal Details')),
        body: _PersonalDetailsSkeleton(
          isDark: isDark,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
        ),
      );
    }

    if (patient == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Personal Details')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AppColors.errorBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    LucideIcons.circleAlert,
                    color: AppColors.error,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Unable to load personal details.',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'We had trouble retrieving your account information. Please try again.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(authControllerProvider),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Try Again'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => context.pop(),
                  child: const Text('Go to Profile'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final initials = patient.firstName.isNotEmpty
        ? patient.firstName[0].toUpperCase()
        : 'A';
    final dobFormatted = DateFormat('d MMMM y').format(patient.dateOfBirth);
    final ageYears = _computeAge(patient.dateOfBirth);
    final genderLabel =
        (patient.gender == null || patient.gender!.trim().isEmpty)
            ? 'Not specified'
            : patient.gender!;
    final isIncomplete =
        patient.phone.trim().isEmpty || genderLabel == 'Prefer not to say';
    final isOffline = authState.hasError;

    final basicInfoCard = _DetailSectionCard(
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      rows: [
        _DetailRowData(
          icon: LucideIcons.user,
          label: 'Full Name',
          value: patient.fullName,
        ),
        _DetailRowData(
          icon: LucideIcons.calendar,
          label: 'Date of Birth',
          value: dobFormatted,
        ),
        _DetailRowData(
          icon: LucideIcons.clock3,
          label: 'Age',
          value: '$ageYears years',
        ),
        _DetailRowData(
          icon: LucideIcons.users,
          label: 'Gender',
          value: genderLabel,
        ),
      ],
    );

    final contactInfoCard = _DetailSectionCard(
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      rows: [
        _DetailRowData(
          icon: LucideIcons.mail,
          label: 'Email Address',
          value: patient.email,
          subStatus: patient.isEmailVerified ? 'Verified' : 'Pending verification',
          subStatusSuccess: patient.isEmailVerified,
          trailingWidget: TextButton(
            style: TextButton.styleFrom(
              backgroundColor: isDark
                  ? const Color(0xFF0E3E3A)
                  : AppColors.primaryContainer,
              foregroundColor: primaryColor,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            onPressed: () => _showChangeEmailInfo(patient),
            child: const Text(
              'Change Email',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ),
        ),
        _DetailRowData(
          icon: LucideIcons.phone,
          label: 'Phone Number',
          value: patient.phone.trim().isEmpty
              ? 'Not added yet'
              : patient.phone.trim(),
        ),
        _DetailRowData(
          icon: LucideIcons.messageSquare,
          label: 'Preferred Contact Method',
          value: _preferredContact,
          onTap: () => _showPreferredContactPicker(patient.id),
        ),
      ],
    );

    final accountInfoCard = _DetailSectionCard(
      surfaceColor: surfaceColor,
      borderColor: borderColor,
      rows: [
        const _DetailRowData(
          icon: LucideIcons.badgeCheck,
          label: 'Account Type',
          value: 'Patient',
        ),
        const _DetailRowData(
          icon: LucideIcons.calendarDays,
          label: 'Member Since',
          value: 'December 2026',
        ),
        _DetailRowData(
          icon: LucideIcons.keyRound,
          label: 'Sign-in Method',
          value: patient.avatarUrl != null &&
                  patient.avatarUrl!.contains('googleusercontent')
              ? 'Google'
              : 'Email',
        ),
        _DetailRowData(
          icon: LucideIcons.shieldCheck,
          label: 'Email Status',
          value: patient.isEmailVerified ? 'Verified' : 'Unverified',
          subStatusSuccess: patient.isEmailVerified,
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Personal Details'),
        actions: [
          IconButton(
            key: const Key('personalDetailsTopEditButton'),
            tooltip: 'Edit Personal Details',
            onPressed: isOffline ? null : _openEditProfile,
            icon: const Icon(LucideIcons.pencil, size: 19),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 700;
          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Your personal information',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'View and manage the basic account details tied to your Healora account.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      if (isOffline) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF3A2B12)
                                : AppColors.warningBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.wifiOff,
                                size: 16,
                                color: AppColors.warningText,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'You are offline. Showing your last saved information.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: isDark
                                        ? AppColors.warning
                                        : AppColors.warningText,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ] else if (isIncomplete) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3E3A)
                                : AppColors.primaryContainer,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                LucideIcons.sparkles,
                                size: 18,
                                color: primaryColor,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Complete your personal details to personalize your care experience.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _openEditProfile,
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            InkWell(
                              onTap: _isUploadingPhoto
                                  ? null
                                  : () => _openPhotoOptions(patient),
                              customBorder: const CircleBorder(),
                              child: Stack(
                                children: [
                                  PatientAvatar(
                                    radius: 28,
                                    avatarUrl: patient.avatarUrl,
                                    previewBytes: _pendingBytes,
                                    fallbackInitials: initials,
                                  ),
                                  if (_isUploadingPhoto)
                                    const Positioned.fill(
                                      child: CircleAvatar(
                                        backgroundColor: Colors.black45,
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                    ),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: primaryColor,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: surfaceColor,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.camera_alt_rounded,
                                        size: 11,
                                        color: isDark
                                            ? AppColors.darkBackground
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? const Color(0xFF0E3E3A)
                                          : AppColors.primaryContainer,
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      'Patient',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w700,
                                        color: primaryColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    patient.fullName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.titleMedium?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    patient.email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(
                                        patient.isEmailVerified
                                            ? Icons.verified_rounded
                                            : Icons.pending_outlined,
                                        size: 14,
                                        color: patient.isEmailVerified
                                            ? AppColors.success
                                            : AppColors.warning,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        patient.isEmailVerified
                                            ? 'Email Verified'
                                            : 'Verification Pending',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: patient.isEmailVerified
                                              ? AppColors.successText
                                              : AppColors.warningText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (isWide)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Basic Information',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  basicInfoCard,
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Contact Information',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  contactInfoCard,
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        Text(
                          'Basic Information',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        basicInfoCard,
                        const SizedBox(height: 20),
                        Text(
                          'Contact Information',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        contactInfoCard,
                      ],
                      const SizedBox(height: 20),
                      Text(
                        'Account Information',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      accountInfoCard,
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3E3A)
                              : const Color(0xFFE6F7F4),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.shieldCheck,
                                  size: 17,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Your information, your control',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'You can review and manage your personal information and privacy preferences at any time.',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryColor,
                                side: BorderSide(color: borderColor),
                                backgroundColor: surfaceColor,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () => context.push('/privacy'),
                              child: const Text(
                                'Manage Privacy  >',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  border: Border(top: BorderSide(color: borderColor)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      key: const Key('editPersonalDetailsButton'),
                      onPressed: isOffline ? null : _openEditProfile,
                      icon: const Icon(LucideIcons.pencil, size: 17),
                      label: Text(
                        isOffline
                            ? 'Editing Unavailable Offline'
                            : 'Edit Personal Details',
                      ),
                    ),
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

class _DetailRowData {
  const _DetailRowData({
    required this.icon,
    required this.label,
    required this.value,
    this.subStatus,
    this.subStatusSuccess = true,
    this.trailingWidget,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? subStatus;
  final bool subStatusSuccess;
  final Widget? trailingWidget;
  final VoidCallback? onTap;
}

class _DetailSectionCard extends StatelessWidget {
  const _DetailSectionCard({
    required this.surfaceColor,
    required this.borderColor,
    required this.rows,
  });

  final Color surfaceColor;
  final Color borderColor;
  final List<_DetailRowData> rows;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final iconBg = isDark ? const Color(0xFF0F3B36) : const Color(0xFFE6F7F4);
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            InkWell(
              onTap: rows[i].onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        rows[i].icon,
                        size: 17,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            rows[i].label,
                            style: textTheme.labelSmall?.copyWith(
                              color: subtleText,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            rows[i].value,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          if (rows[i].subStatus != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              rows[i].subStatus!,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: rows[i].subStatusSuccess
                                    ? AppColors.successText
                                    : AppColors.warningText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (rows[i].trailingWidget != null)
                      rows[i].trailingWidget!
                    else if (rows[i].onTap != null)
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: subtleText,
                      ),
                  ],
                ),
              ),
            ),
            if (i < rows.length - 1)
              Divider(
                height: 1,
                indent: 62,
                color: borderColor.withValues(alpha: 0.7),
              ),
          ],
        ],
      ),
    );
  }
}

class _PersonalDetailsSkeleton extends StatelessWidget {
  const _PersonalDetailsSkeleton({
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
  });

  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final block =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          height: 20,
          width: 180,
          decoration: BoxDecoration(
            color: block,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 92,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
        ),
        const SizedBox(height: 16),
        Container(
          height: 210,
          decoration: BoxDecoration(
            color: surfaceColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
        ),
      ],
    );
  }
}
