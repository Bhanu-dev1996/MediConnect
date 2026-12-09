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
import 'package:mediconnect/features/profile/presentation/profile_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  static const String _indiaDialCode = '+91';
  static const List<String> _genderOptions = [
    'Male',
    'Female',
    'Non-binary',
    'Other',
    'Prefer not to say',
  ];
  static const List<String> _contactMethods = [
    'Email',
    'Phone',
    'No pref.',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _imagePicker = ImagePicker();

  String _initialName = '';
  String _initialPhone = '';
  DateTime? _initialDob;
  DateTime? _dateOfBirth;
  String _initialGender = 'Prefer not to say';
  String _gender = 'Prefer not to say';
  String _initialContactMethod = 'Email';
  String _preferredContact = 'Email';

  Uint8List? _pendingAvatarBytes;
  bool _isUploadingPhoto = false;
  bool _isSaving = false;
  String? _saveErrorMessage;
  bool _initializedFromPatient = false;

  @override
  void initState() {
    super.initState();
    _syncFromPatient();
  }

  void _syncFromPatient() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    final rawPhone = patient.phone.trim();
    final strippedPhone = rawPhone.startsWith(_indiaDialCode)
        ? rawPhone.substring(_indiaDialCode.length).trim()
        : rawPhone;
    final resolvedGender = _genderOptions.contains(patient.gender)
        ? patient.gender!
        : 'Prefer not to say';

    _initialName = patient.fullName;
    _initialPhone = strippedPhone;
    _initialDob = patient.dateOfBirth;
    _initialGender = resolvedGender;

    _nameController.text = _initialName;
    _phoneController.text = _initialPhone;
    _dateOfBirth = _initialDob;
    _gender = _initialGender;
    _initializedFromPatient = true;

    final prefs = await SharedPreferences.getInstance();
    final savedContact =
        prefs.getString('healora_preferred_contact_${patient.id}');
    if (savedContact != null && _contactMethods.contains(savedContact)) {
      _initialContactMethod = savedContact;
      if (mounted) {
        setState(() => _preferredContact = savedContact);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  bool get _isDirty {
    if (!_initializedFromPatient) return false;
    return _nameController.text.trim() != _initialName.trim() ||
        _phoneController.text.trim() != _initialPhone.trim() ||
        _dateOfBirth != _initialDob ||
        _gender != _initialGender ||
        _preferredContact != _initialContactMethod;
  }

  Future<bool> _confirmDiscardIfDirty() async {
    if (!_isDirty || _isSaving) return true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final discard = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: false,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final textTheme = Theme.of(sheetCtx).textTheme;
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
                        ? const Color(0xFF3A2B12)
                        : AppColors.warningBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    LucideIcons.triangleAlert,
                    color: AppColors.warningText,
                    size: 24,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Discard unsaved changes?',
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'You have unsaved changes. Are you sure you want to leave? Any unsaved edits will be lost.',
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
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(false),
                        child: const Text('Keep Editing'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          foregroundColor: AppColors.error,
                          side: BorderSide(
                            color: AppColors.error.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => Navigator.of(sheetCtx).pop(true),
                        child: const Text('Discard Changes'),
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
    return discard == true;
  }

  Future<void> _handleExit() async {
    final allow = await _confirmDiscardIfDirty();
    if (allow && mounted) {
      context.pop();
    }
  }

  Future<void> _openPhotoSheet(bool hasPhoto) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Change Profile Picture',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(LucideIcons.camera),
                  title: const Text('Take Photo'),
                  onTap: () => Navigator.of(sheetCtx).pop('camera'),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.image),
                  title: const Text('Choose from Gallery'),
                  onTap: () => Navigator.of(sheetCtx).pop('gallery'),
                ),
                if (hasPhoto)
                  ListTile(
                    leading: const Icon(
                      LucideIcons.trash2,
                      color: AppColors.error,
                    ),
                    title: const Text(
                      'Remove Current Photo',
                      style: TextStyle(color: AppColors.error),
                    ),
                    onTap: () => Navigator.of(sheetCtx).pop('remove'),
                  ),
                const SizedBox(height: 6),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    if (action == 'camera') {
      await _pickAndUploadPhoto(ImageSource.camera);
    } else if (action == 'gallery') {
      await _pickAndUploadPhoto(ImageSource.gallery);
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
        _pendingAvatarBytes = bytes;
        _isUploadingPhoto = true;
      });
      await ref.read(authControllerProvider.notifier).uploadProfileAvatar(
            bytes: bytes,
            filename: picked.name.isNotEmpty ? picked.name : 'avatar.jpg',
          );
      if (!mounted) return;
      setState(() {
        _pendingAvatarBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile photo updated.')),
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _pendingAvatarBytes = null;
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
        _pendingAvatarBytes = null;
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
        _pendingAvatarBytes = null;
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

  Future<void> _pickDob() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(1995, 1, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _dateOfBirth = picked);
    }
  }

  Future<void> _openGenderSheet() async {
    var draft = _gender;
    final confirmed = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
          final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
          final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Select Gender',
                    style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 10),
                  for (final option in _genderOptions) ...[
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setSheetState(() => draft = option),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: draft == option
                              ? (isDark
                                  ? const Color(0xFF0E3E3A)
                                  : AppColors.primaryContainer)
                              : null,
                          borderRadius: BorderRadius.circular(12),
                          border: draft == option
                              ? Border.all(color: primaryColor)
                              : Border.all(
                                  color: borderColor.withValues(alpha: 0.4),
                                ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              option,
                              style: TextStyle(
                                fontWeight: draft == option
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                            Icon(
                              draft == option
                                  ? Icons.radio_button_checked_rounded
                                  : Icons.radio_button_off_rounded,
                              size: 20,
                              color: draft == option
                                  ? primaryColor
                                  : Theme.of(sheetCtx)
                                      .colorScheme
                                      .onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 6),
                  FilledButton(
                    onPressed: () => Navigator.of(sheetCtx).pop(draft),
                    child: const Text('Confirm'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (confirmed != null && mounted) {
      setState(() => _gender = confirmed);
    }
  }

  Future<void> _saveChanges(Patient patient) async {
    setState(() => _saveErrorMessage = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _isSaving = true);
    try {
      final fullName = _nameController.text.trim();
      final rawPhone = _phoneController.text.trim();
      final fullPhone = rawPhone.isEmpty
          ? ''
          : (rawPhone.startsWith('+') ? rawPhone : '$_indiaDialCode $rawPhone');

      await ref.read(authControllerProvider.notifier).updateProfile(
            fullName: fullName,
            phone: fullPhone,
            bloodGroup: patient.bloodGroup,
            allergies: patient.allergies,
            dateOfBirth: _dateOfBirth,
            gender: _gender,
          );

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'healora_preferred_contact_${patient.id}',
        _preferredContact,
      );

      if (!mounted) return;
      _initialName = fullName;
      _initialPhone = rawPhone;
      _initialDob = _dateOfBirth;
      _initialGender = _gender;
      _initialContactMethod = _preferredContact;
      setState(() => _isSaving = false);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully'),
        ),
      );
      context.pop();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveErrorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _saveErrorMessage =
            'Unable to save changes. Please check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    if (patient == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final hasPhoto =
        _pendingAvatarBytes != null || (patient.avatarUrl?.isNotEmpty ?? false);
    final initials = patient.firstName.isNotEmpty
        ? patient.firstName[0].toUpperCase()
        : 'A';

    return PopScope(
      canPop: !_isDirty && !_isSaving,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final allow = await _confirmDiscardIfDirty();
        if (allow && mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _handleExit,
          ),
          title: const Text('Edit Profile'),
          actions: [
            TextButton(
              onPressed: _isSaving ? null : _handleExit,
              child: Text(
                'Cancel',
                style: TextStyle(color: subtleText),
              ),
            ),
          ],
        ),
        body: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_saveErrorMessage != null) ...[
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF3A181B)
                                : AppColors.errorBg,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                LucideIcons.circleAlert,
                                size: 18,
                                color: AppColors.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _saveErrorMessage!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: isDark
                                        ? AppColors.error
                                        : AppColors.errorText,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Text(
                        'Update your information',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Keep your personal details up to date for a more personalized healthcare experience.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 20),
                      Center(
                        child: InkWell(
                          key: const Key('editProfilePhotoButton'),
                          customBorder: const CircleBorder(),
                          onTap: (_isUploadingPhoto || _isSaving)
                              ? null
                              : () => _openPhotoSheet(hasPhoto),
                          child: Stack(
                            children: [
                              PatientAvatar(
                                radius: 42,
                                avatarUrl: patient.avatarUrl,
                                previewBytes: _pendingAvatarBytes,
                                fallbackInitials: initials,
                              ),
                              if (_isUploadingPhoto)
                                const Positioned.fill(
                                  child: CircleAvatar(
                                    backgroundColor: Colors.black45,
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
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
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: primaryColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: surfaceColor,
                                      width: 2,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.camera_alt_rounded,
                                    size: 14,
                                    color: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: TextButton(
                          onPressed: (_isUploadingPhoto || _isSaving)
                              ? null
                              : () => _openPhotoSheet(hasPhoto),
                          child: Text(
                            _isUploadingPhoto
                                ? 'Uploading Photo...'
                                : 'Change Profile Picture',
                            style: TextStyle(
                              color: primaryColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Personal Information',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextFormField(
                        key: const Key('editProfileNameField'),
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        decoration: const InputDecoration(
                          labelText: 'Full Name *',
                          prefixIcon: Icon(LucideIcons.user, size: 18),
                        ),
                        validator: (v) => (v?.trim().length ?? 0) < 2
                            ? 'Please enter your full name.'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Date of Birth (Optional)',
                            style: textTheme.labelMedium?.copyWith(
                              color: subtleText,
                            ),
                          ),
                          if (_dateOfBirth != null)
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () =>
                                  setState(() => _dateOfBirth = null),
                              child: Text(
                                'Clear',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: primaryColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      InkWell(
                        key: const Key('editProfileDobField'),
                        onTap: _pickDob,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            prefixIcon: Icon(LucideIcons.calendar, size: 18),
                            suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                          ),
                          child: Text(
                            _dateOfBirth == null
                                ? 'Select date of birth'
                                : DateFormat('d MMMM y').format(_dateOfBirth!),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      InkWell(
                        key: const Key('editProfileGenderField'),
                        onTap: _openGenderSheet,
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Gender (Optional)',
                            prefixIcon: Icon(LucideIcons.users, size: 18),
                            suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                          ),
                          child: Text(_gender),
                        ),
                      ),
                      const SizedBox(height: 22),
                      Text(
                        'Contact Information',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Row(
                          children: [
                            Icon(LucideIcons.mail, size: 18, color: subtleText),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                patient.email,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: patient.isEmailVerified
                                    ? (isDark
                                        ? const Color(0xFF143524)
                                        : AppColors.successBg)
                                    : AppColors.warningBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                patient.isEmailVerified ? 'Verified' : 'Pending',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: patient.isEmailVerified
                                      ? AppColors.successText
                                      : AppColors.warningText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 56,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Text(
                                  '🇮🇳',
                                  style: TextStyle(fontSize: 16),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  _indiaDialCode,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              key: const Key('editProfilePhoneField'),
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Phone Number (Optional)',
                                hintText: '98765 43210',
                                prefixIcon: Icon(LucideIcons.phone, size: 18),
                              ),
                              validator: (v) {
                                final s = v?.trim() ?? '';
                                if (s.isNotEmpty && s.length < 7) {
                                  return 'Please enter a valid phone number.';
                                }
                                return null;
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Preferred Contact Method (Optional)',
                        style: textTheme.labelMedium?.copyWith(
                          color: subtleText,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          for (var i = 0; i < _contactMethods.length; i++) ...[
                            Expanded(
                              child: _ContactMethodOption(
                                label: _contactMethods[i],
                                icon: switch (_contactMethods[i]) {
                                  'Email' => LucideIcons.mail,
                                  'Phone' => LucideIcons.phone,
                                  _ => LucideIcons.ban,
                                },
                                selected:
                                    _preferredContact == _contactMethods[i],
                                onTap: () => setState(
                                  () => _preferredContact = _contactMethods[i],
                                ),
                              ),
                            ),
                            if (i < _contactMethods.length - 1)
                              const SizedBox(width: 8),
                          ],
                        ],
                      ),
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
                                  LucideIcons.lock,
                                  size: 16,
                                  color: primaryColor,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Account Security',
                                  style: textTheme.labelLarge?.copyWith(
                                    color: primaryColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'You can manage your password and session security settings in Account & Security.',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryColor,
                                backgroundColor: surfaceColor,
                                side: BorderSide(color: borderColor),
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
                              onPressed: () => showAccountSecuritySheet(
                                context,
                                ref,
                                patient: patient,
                              ),
                              child: const Text(
                                'Manage Account Security',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 15,
                            color: subtleText,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Your personal details are kept private and protected.',
                              style: textTheme.labelSmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => context.push('/privacy'),
                            child: Text(
                              'Privacy Policy',
                              style: TextStyle(
                                fontSize: 12,
                                color: primaryColor,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              decoration: BoxDecoration(
                color: surfaceColor,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        key: const Key('saveEditProfileButton'),
                        onPressed: (_isSaving || _isUploadingPhoto)
                            ? null
                            : () => _saveChanges(patient),
                        child: _isSaving
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 10),
                                  Text('Saving Changes...'),
                                ],
                              )
                            : const Text('Save Changes'),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _isSaving ? null : _handleExit,
                      child: Text(
                        'Cancel',
                        style: TextStyle(color: subtleText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ContactMethodOption extends StatelessWidget {
  const _ContactMethodOption({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final selectedBg =
        isDark ? const Color(0xFF0E3E3A) : AppColors.primaryContainer;

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? selectedBg : surfaceColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? primaryColor : borderColor,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 15,
              color: selected
                  ? primaryColor
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? primaryColor : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
