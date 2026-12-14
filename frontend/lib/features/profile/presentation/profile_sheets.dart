import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/core/widgets/healora_date_picker.dart';
import 'package:mediconnect/core/widgets/healora_phone_field.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/addresses_data.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_data.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_screen.dart';
import 'package:mediconnect/features/profile/presentation/manage_addresses_screen.dart';
import 'package:mediconnect/features/support/presentation/about_healora_screen.dart';
import 'package:mediconnect/features/support/presentation/send_feedback_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

export 'package:mediconnect/features/profile/presentation/addresses_data.dart';
export 'package:mediconnect/features/profile/presentation/emergency_contacts_data.dart';
export 'package:mediconnect/features/profile/presentation/logout_confirmation_sheet.dart';

Future<void> showPersonalDetailsSheet(
  BuildContext context, {
  required Patient patient,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _PersonalDetailsSheet(patient: patient),
  );
}

class _PersonalDetailsSheet extends ConsumerStatefulWidget {
  const _PersonalDetailsSheet({required this.patient});

  final Patient patient;

  @override
  ConsumerState<_PersonalDetailsSheet> createState() =>
      _PersonalDetailsSheetState();
}

class _PersonalDetailsSheetState extends ConsumerState<_PersonalDetailsSheet> {
  static const _genderOptions = [
    'Female',
    'Male',
    'Non-binary',
    'Prefer not to say',
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  final _imagePicker = ImagePicker();

  DateTime? _dob;
  late String _gender;
  Uint8List? _pendingBytes;
  bool _isUploadingPhoto = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.patient.fullName);
    _phoneCtrl = TextEditingController(
      text: stripIndiaDialCode(widget.patient.phone),
    );
    _dob = widget.patient.dateOfBirth;
    _gender = _genderOptions.contains(widget.patient.gender)
        ? widget.patient.gender!
        : 'Prefer not to say';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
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
            content: Text('Please select an image under 2 MB.'),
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
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _isUploadingPhoto = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    }
  }

  Future<void> _pickDob() async {
    final picked = await showHealoraDatePicker(
      context: context,
      title: 'Select Date of Birth',
      initialDate: _dob ?? DateTime(1995, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      onClear: () => setState(() => _dob = null),
    );
    if (picked != null && mounted) {
      setState(() => _dob = picked);
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Full name must be at least 2 characters.'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      final fullPhone = formatIndiaPhone(_phoneCtrl.text);
      final current =
          ref.read(authControllerProvider).value ?? widget.patient;
      await ref.read(authControllerProvider.notifier).updateProfile(
            fullName: name,
            phone: fullPhone,
            bloodGroup: current.bloodGroup,
            allergies: current.allergies,
            dateOfBirth: _dob,
            gender: _gender,
          );
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Personal details updated.')),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = ref.watch(authControllerProvider).value ?? widget.patient;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final hasPhoto =
        _pendingBytes != null || (current.avatarUrl?.isNotEmpty ?? false);

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Personal Details',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            Center(
              child: Stack(
                children: [
                  PatientAvatar(
                    radius: 36,
                    avatarUrl: current.avatarUrl,
                    previewBytes: _pendingBytes,
                    fallbackInitials:
                        current.firstName.isNotEmpty
                            ? current.firstName[0].toUpperCase()
                            : 'A',
                  ),
                  if (_isUploadingPhoto)
                    const Positioned.fill(
                      child: CircleAvatar(
                        backgroundColor: Colors.black45,
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                TextButton.icon(
                  onPressed: _isUploadingPhoto
                      ? null
                      : () => _pickPhoto(ImageSource.gallery),
                  icon: const Icon(LucideIcons.image, size: 16),
                  label: const Text('Gallery'),
                ),
                TextButton.icon(
                  onPressed: _isUploadingPhoto
                      ? null
                      : () => _pickPhoto(ImageSource.camera),
                  icon: const Icon(LucideIcons.camera, size: 16),
                  label: const Text('Camera'),
                ),
                if (hasPhoto)
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    onPressed: _isUploadingPhoto ? null : _removePhoto,
                    icon: const Icon(LucideIcons.trash2, size: 16),
                    label: const Text('Remove'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Full name',
                prefixIcon: Icon(LucideIcons.user, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            HealoraPhoneField(
              controller: _phoneCtrl,
              labelText: 'Phone number',
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: _pickDob,
              borderRadius: BorderRadius.circular(12),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Date of birth',
                  prefixIcon: Icon(LucideIcons.calendar, size: 18),
                  suffixIcon: Icon(Icons.chevron_right_rounded),
                ),
                child: Text(
                  _dob == null ? 'Select date' : DateFormatters.shortDate(_dob!),
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _gender,
              decoration: const InputDecoration(
                labelText: 'Gender',
                prefixIcon: Icon(LucideIcons.users, size: 18),
              ),
              items: _genderOptions
                  .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _gender = v);
              },
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: (_isSaving || _isUploadingPhoto) ? null : _save,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Save Changes'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showHealthProfileSheet(
  BuildContext context, {
  required Patient patient,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _HealthProfileSheet(patient: patient),
  );
}

class _HealthProfileSheet extends ConsumerStatefulWidget {
  const _HealthProfileSheet({required this.patient});

  final Patient patient;

  @override
  ConsumerState<_HealthProfileSheet> createState() =>
      _HealthProfileSheetState();
}

class _HealthProfileSheetState extends ConsumerState<_HealthProfileSheet> {
  static const _bloodGroups = [
    'A+',
    'A-',
    'B+',
    'B-',
    'O+',
    'O-',
    'AB+',
    'AB-',
  ];

  late String _bloodGroup;
  late final TextEditingController _allergiesCtrl;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _bloodGroup = _bloodGroups.contains(widget.patient.bloodGroup)
        ? widget.patient.bloodGroup
        : 'O+';
    _allergiesCtrl = TextEditingController(
      text: widget.patient.allergies.join(', '),
    );
  }

  @override
  void dispose() {
    _allergiesCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveHealthInfo() async {
    setState(() => _isSaving = true);
    try {
      final current =
          ref.read(authControllerProvider).value ?? widget.patient;
      final allergies = _allergiesCtrl.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
      await ref.read(authControllerProvider.notifier).updateProfile(
            fullName: current.fullName,
            phone: current.phone,
            bloodGroup: _bloodGroup,
            allergies: allergies,
            dateOfBirth: current.dateOfBirth,
            gender: current.gender,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Health profile saved.')),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _addFamilyMember() async {
    final nameCtrl = TextEditingController();
    final relationCtrl = TextEditingController();
    String bg = 'O+';

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Family Member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('familyNameField'),
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('familyRelationField'),
                controller: relationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Relationship (e.g., Spouse, Parent)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: bg,
                decoration: const InputDecoration(labelText: 'Blood group'),
                items: _bloodGroups
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => bg = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('saveFamilyButton'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (added == true && nameCtrl.text.trim().length >= 2 && mounted) {
      await ref.read(authControllerProvider.notifier).addFamilyMember(
            FamilyMember(
              id: 'fam-${DateTime.now().millisecondsSinceEpoch}',
              fullName: nameCtrl.text.trim(),
              relationship: relationCtrl.text.trim().isEmpty
                  ? 'Dependent'
                  : relationCtrl.text.trim(),
              bloodGroup: bg,
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value ?? widget.patient;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Health Profile',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _bloodGroup,
              decoration: const InputDecoration(
                labelText: 'Blood group',
                prefixIcon: Icon(Icons.bloodtype_outlined, size: 18),
              ),
              items: _bloodGroups
                  .map((bg) => DropdownMenuItem(value: bg, child: Text(bg)))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _bloodGroup = v);
              },
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _allergiesCtrl,
              decoration: const InputDecoration(
                labelText: 'Known allergies (comma separated)',
                hintText: 'e.g., Penicillin, Peanuts',
                prefixIcon: Icon(Icons.warning_amber_outlined, size: 18),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _isSaving ? null : _saveHealthInfo,
              child: _isSaving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Update Health Details'),
            ),
            const Divider(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Family Members',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                TextButton.icon(
                  key: const Key('addFamilyMemberButton'),
                  onPressed: _addFamilyMember,
                  icon: const Icon(Icons.person_add_outlined, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            if (patient.familyMembers.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text('No family members added yet.'),
              )
            else
              for (final member in patient.familyMembers)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(
                      Icons.family_restroom_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                  ),
                  title: Text(member.fullName),
                  subtitle: Text('${member.relationship} • Blood ${member.bloodGroup}'),
                  trailing: IconButton(
                    tooltip: 'Remove',
                    onPressed: () => ref
                        .read(authControllerProvider.notifier)
                        .removeFamilyMember(member.id),
                    icon: const Icon(Icons.delete_outline, size: 20),
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

Future<void> showEmergencyContactsSheet(
  BuildContext context, {
  required String userId,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => EmergencyContactsScreen(userId: userId),
    ),
  );
}

Future<void> showManageAddressesSheet(
  BuildContext context, {
  required String userId,
}) async {
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ManageAddressesScreen(userId: userId),
    ),
  );
}

Future<void> showNotificationPreferencesSheet(
  BuildContext context, {
  required bool appointmentReminders,
  required bool medicationReminders,
  required Future<void> Function(bool appt, bool med) onSave,
}) async {
  bool appt = appointmentReminders;
  bool med = medicationReminders;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Notification Preferences',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              AppSwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Appointment Reminders'),
                subtitle: const Text('Alerts 24h and 1h before visits'),
                value: appt,
                onChanged: (v) async {
                  setSheetState(() => appt = v);
                  await onSave(appt, med);
                },
              ),
              const Divider(height: 1),
              AppSwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Medication Reminders'),
                subtitle: const Text('Daily dose schedule alerts'),
                value: med,
                onChanged: (v) async {
                  setSheetState(() => med = v);
                  await onSave(appt, med);
                },
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/notifications');
                },
                icon: const Icon(LucideIcons.bell, size: 18),
                label: const Text('Open Notification Inbox'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

Future<void> showAppearanceSheet(
  BuildContext context,
  WidgetRef ref, {
  Future<void> Function(ThemeMode mode)? onSyncTheme,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) {
      final current = ref.read(themeModeProvider);
      final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Appearance',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              for (final opt in const [
                (ThemeMode.light, 'Light', 'Clean bright surfaces', LucideIcons.sun),
                (ThemeMode.dark, 'Dark', 'Comfortable low-light palette', LucideIcons.moon),
                (ThemeMode.system, 'System', 'Follow device display settings', LucideIcons.smartphone),
              ])
                ListTile(
                  key: opt.$1 == ThemeMode.dark
                      ? const Key('darkModeOptionTile')
                      : null,
                  leading: Icon(opt.$4, color: primaryColor),
                  title: Text(opt.$2),
                  subtitle: Text(opt.$3),
                  trailing: current == opt.$1
                      ? Icon(Icons.check_rounded, color: primaryColor)
                      : null,
                  onTap: () async {
                    ref.read(themeModeProvider.notifier).setThemeMode(opt.$1);
                    Navigator.of(sheetCtx).pop();
                    if (onSyncTheme != null) {
                      await onSyncTheme(opt.$1);
                    }
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<String?> showLanguageSheet(
  BuildContext context, {
  required String currentLanguage,
}) {
  const languages = [
    'English',
    'Hindi',
    'Tamil',
    'Telugu',
    'Kannada',
  ];
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) {
      final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
      return SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Select Language',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 8),
              for (final lang in languages)
                ListTile(
                  title: Text(lang),
                  trailing: currentLanguage == lang
                      ? Icon(Icons.check_rounded, color: primaryColor)
                      : null,
                  onTap: () => Navigator.of(sheetCtx).pop(lang),
                ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showAccountSecuritySheet(
  BuildContext context,
  WidgetRef ref, {
  required Patient patient,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Account & Security',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(LucideIcons.mail, color: primaryColor),
                title: const Text('Registered Email'),
                subtitle: Text(patient.email),
                trailing: Icon(
                  patient.isEmailVerified
                      ? Icons.verified_rounded
                      : Icons.pending_outlined,
                  color: patient.isEmailVerified
                      ? AppColors.success
                      : AppColors.warning,
                ),
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(LucideIcons.keyRound, color: primaryColor),
                title: const Text('Change / Reset Password'),
                subtitle: const Text('Send a password reset link to your email'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  try {
                    await ref
                        .read(authControllerProvider.notifier)
                        .requestPasswordReset(patient.email);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Password reset instructions sent to ${patient.email}.',
                          ),
                        ),
                      );
                    }
                  } on AppException catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(e.message),
                          backgroundColor: AppColors.error,
                        ),
                      );
                    }
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showPrivacyDataSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Privacy & Data',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.shieldCheck, color: AppColors.primary),
                title: const Text('Privacy Policy'),
                subtitle: const Text('How Healora protects your account data'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.of(sheetCtx).pop();
                  context.push('/privacy');
                },
              ),
              const Divider(height: 1),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.trash2, color: AppColors.error),
                title: const Text(
                  'Delete Account',
                  style: TextStyle(color: AppColors.error, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text('Sign out and clear local session data'),
                onTap: () async {
                  Navigator.of(sheetCtx).pop();
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dCtx) => AlertDialog(
                      title: const Text('Delete Account?'),
                      content: const Text(
                        'This will clear your local session and return you to the sign-in screen.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(dCtx).pop(false),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.error,
                          ),
                          onPressed: () => Navigator.of(dCtx).pop(true),
                          child: const Text('Confirm'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    await ref.read(authControllerProvider.notifier).signOut();
                  }
                },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showSendFeedbackSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    await router.push('/feedback');
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const SendFeedbackScreen(),
    ),
  );
}

Future<void> showAboutHealoraSheet(BuildContext context) async {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    await router.push('/about');
    return;
  }
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => const AboutHealoraScreen(),
    ),
  );
}
