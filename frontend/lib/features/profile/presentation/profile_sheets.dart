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
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EmergencyContactItem {
  const EmergencyContactItem({
    required this.id,
    required this.name,
    required this.relationship,
    required this.phone,
  });

  final String id;
  final String name;
  final String relationship;
  final String phone;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'relationship': relationship,
        'phone': phone,
      };

  factory EmergencyContactItem.fromJson(Map<String, dynamic> json) =>
      EmergencyContactItem(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        relationship: json['relationship'] as String? ?? 'Family',
        phone: json['phone'] as String? ?? '',
      );
}

class SavedAddressItem {
  const SavedAddressItem({
    required this.id,
    required this.label,
    required this.addressLine,
    required this.city,
    required this.pincode,
  });

  final String id;
  final String label;
  final String addressLine;
  final String city;
  final String pincode;

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'addressLine': addressLine,
        'city': city,
        'pincode': pincode,
      };

  factory SavedAddressItem.fromJson(Map<String, dynamic> json) =>
      SavedAddressItem(
        id: json['id'] as String? ?? '',
        label: json['label'] as String? ?? 'Home',
        addressLine: json['addressLine'] as String? ?? '',
        city: json['city'] as String? ?? '',
        pincode: json['pincode'] as String? ?? '',
      );
}

Future<bool> showLogoutConfirmationSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: false,
    isScrollControlled: true,
    backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) {
      final textTheme = Theme.of(sheetCtx).textTheme;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF3A181B)
                      : const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: AppColors.error,
                  size: 24,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Log out of Healora?',
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'You can sign back in anytime using your registered email and password. Your medical records and appointments remain safely stored.',
                textAlign: TextAlign.center,
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('cancelLogoutButton'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(false),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      key: const Key('confirmLogoutButton'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        backgroundColor: AppColors.error,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(true),
                      child: const Text('Log Out'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
  return confirmed == true;
}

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
  static const _indiaDialCode = '+91';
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
    final rawPhone = widget.patient.phone.trim();
    _phoneCtrl = TextEditingController(
      text: rawPhone.startsWith(_indiaDialCode)
          ? rawPhone.substring(_indiaDialCode.length).trim()
          : rawPhone,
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
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(1995, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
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
      final rawPhone = _phoneCtrl.text.trim();
      final fullPhone = rawPhone.isEmpty
          ? ''
          : (rawPhone.startsWith('+') ? rawPhone : '$_indiaDialCode $rawPhone');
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
            TextField(
              controller: _phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number (+91)',
                prefixIcon: Icon(LucideIcons.phone, size: 18),
              ),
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
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _EmergencyContactsSheet(userId: userId),
  );
}

class _EmergencyContactsSheet extends StatefulWidget {
  const _EmergencyContactsSheet({required this.userId});

  final String userId;

  @override
  State<_EmergencyContactsSheet> createState() =>
      _EmergencyContactsSheetState();
}

class _EmergencyContactsSheetState extends State<_EmergencyContactsSheet> {
  List<EmergencyContactItem> _contacts = const [];
  bool _loading = true;

  String get _storageKey => 'healora_emergency_contacts_${widget.userId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _contacts = decoded
          .whereType<Map<String, dynamic>>()
          .map(EmergencyContactItem.fromJson)
          .toList();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_contacts.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> _addContact() async {
    final nameCtrl = TextEditingController();
    final relCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Emergency Contact'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Contact name'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: relCtrl,
              decoration: const InputDecoration(
                labelText: 'Relationship (e.g., Spouse, Parent)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: phoneCtrl,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Phone number (+91)',
                hintText: '98765 43210',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true &&
        nameCtrl.text.trim().isNotEmpty &&
        phoneCtrl.text.trim().isNotEmpty &&
        mounted) {
      final rawPhone = phoneCtrl.text.trim();
      final item = EmergencyContactItem(
        id: 'ec-${DateTime.now().millisecondsSinceEpoch}',
        name: nameCtrl.text.trim(),
        relationship: relCtrl.text.trim().isEmpty ? 'Family' : relCtrl.text.trim(),
        phone: rawPhone.startsWith('+') ? rawPhone : '+91 $rawPhone',
      );
      setState(() => _contacts = [..._contacts, item]);
      await _persist();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Emergency Contacts',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                TextButton.icon(
                  onPressed: _addContact,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_contacts.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No emergency contacts added yet. Add a trusted person to notify during emergencies.',
                ),
              )
            else
              for (final c in _contacts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(
                      LucideIcons.phoneCall,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(c.name),
                  subtitle: Text('${c.relationship} • ${c.phone}'),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () async {
                      setState(() {
                        _contacts =
                            _contacts.where((x) => x.id != c.id).toList();
                      });
                      await _persist();
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }
}

Future<void> showManageAddressesSheet(
  BuildContext context, {
  required String userId,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ManageAddressesSheet(userId: userId),
  );
}

class _ManageAddressesSheet extends StatefulWidget {
  const _ManageAddressesSheet({required this.userId});

  final String userId;

  @override
  State<_ManageAddressesSheet> createState() => _ManageAddressesSheetState();
}

class _ManageAddressesSheetState extends State<_ManageAddressesSheet> {
  List<SavedAddressItem> _addresses = const [];
  bool _loading = true;

  String get _storageKey => 'healora_saved_addresses_${widget.userId}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as List<dynamic>;
      _addresses = decoded
          .whereType<Map<String, dynamic>>()
          .map(SavedAddressItem.fromJson)
          .toList();
    }
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_addresses.map((a) => a.toJson()).toList()),
    );
  }

  Future<void> _addAddress() async {
    final labelCtrl = TextEditingController(text: 'Home');
    final lineCtrl = TextEditingController();
    final cityCtrl = TextEditingController();
    final pinCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add Address'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: labelCtrl,
                decoration: const InputDecoration(
                  labelText: 'Label (Home, Work, Parents)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: lineCtrl,
                decoration: const InputDecoration(labelText: 'Street / Flat / Area'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: cityCtrl,
                decoration: const InputDecoration(labelText: 'City & State'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: pinCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'PIN Code'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok == true && lineCtrl.text.trim().isNotEmpty && mounted) {
      final item = SavedAddressItem(
        id: 'addr-${DateTime.now().millisecondsSinceEpoch}',
        label: labelCtrl.text.trim().isEmpty ? 'Home' : labelCtrl.text.trim(),
        addressLine: lineCtrl.text.trim(),
        city: cityCtrl.text.trim(),
        pincode: pinCtrl.text.trim(),
      );
      setState(() => _addresses = [..._addresses, item]);
      await _persist();
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Manage Addresses',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                TextButton.icon(
                  onPressed: _addAddress,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loading)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              )
            else if (_addresses.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('No saved addresses yet.'),
              )
            else
              for (final a in _addresses)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    child: Icon(
                      LucideIcons.mapPin,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),
                  title: Text(a.label),
                  subtitle: Text(
                    [a.addressLine, a.city, a.pincode]
                        .where((p) => p.isNotEmpty)
                        .join(', '),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, size: 20),
                    onPressed: () async {
                      setState(() {
                        _addresses =
                            _addresses.where((x) => x.id != a.id).toList();
                      });
                      await _persist();
                    },
                  ),
                ),
          ],
        ),
      ),
    );
  }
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
              SwitchListTile(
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
              SwitchListTile(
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
  final msgCtrl = TextEditingController();
  int rating = 5;
  bool submitting = false;

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Send Feedback',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                const Text('How has your experience been with Healora?'),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        icon: Icon(
                          i <= rating
                              ? Icons.star_rounded
                              : Icons.star_border_rounded,
                          color: AppColors.warning,
                          size: 32,
                        ),
                        onPressed: () => setSheetState(() => rating = i),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: msgCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Share your thoughts',
                    hintText: 'Tell us what you love or what we can improve...',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: submitting
                      ? null
                      : () async {
                          final msg = msgCtrl.text.trim();
                          if (msg.isEmpty) {
                            ScaffoldMessenger.of(sheetCtx).showSnackBar(
                              const SnackBar(
                                content: Text('Please enter a short feedback message.'),
                              ),
                            );
                            return;
                          }
                          setSheetState(() => submitting = true);
                          try {
                            await ref.read(supportRepositoryProvider).submitTicket(
                                  subject: 'App Feedback ($rating/5 stars)',
                                  category: 'Feedback',
                                  message: msg,
                                );
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Thank you for your feedback!'),
                                ),
                              );
                            }
                          } catch (_) {
                            if (sheetCtx.mounted) {
                              setSheetState(() => submitting = false);
                            }
                          }
                        },
                  child: submitting
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Submit Feedback'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<void> showAboutHealoraSheet(BuildContext context) async {
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'About Healora',
              style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Healora is your unified digital healthcare companion for booking appointments, video consultations, digital medical records, prescriptions, and medication tracking.',
            ),
            const SizedBox(height: 12),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Version'),
              trailing: Text('1.0.0'),
            ),
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Region'),
              trailing: Text('India (INR ₹)'),
            ),
          ],
        ),
      ),
    ),
  );
}
