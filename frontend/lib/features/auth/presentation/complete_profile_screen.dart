import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

class _CountryCodeOption {
  const _CountryCodeOption({
    required this.country,
    required this.dialCode,
  });

  final String country;
  final String dialCode;
}

class CompleteProfileScreen extends ConsumerStatefulWidget {
  const CompleteProfileScreen({super.key});

  @override
  ConsumerState<CompleteProfileScreen> createState() =>
      _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends ConsumerState<CompleteProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _allergiesController = TextEditingController();
  final _imagePicker = ImagePicker();

  DateTime? _dateOfBirth;
  String _gender = 'Prefer not to say';
  String _bloodGroup = 'O+';
  String _dialCode = '+1';
  Uint8List? _pendingAvatarBytes;
  bool _isUploadingPhoto = false;
  bool _isSubmitting = false;

  static const _genderOptions = [
    'Female',
    'Male',
    'Non-binary',
    'Prefer not to say',
  ];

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

  static const _countryCodes = [
    _CountryCodeOption(country: 'United States', dialCode: '+1'),
    _CountryCodeOption(country: 'United Kingdom', dialCode: '+44'),
    _CountryCodeOption(country: 'Canada', dialCode: '+1'),
    _CountryCodeOption(country: 'India', dialCode: '+91'),
    _CountryCodeOption(country: 'Australia', dialCode: '+61'),
  ];

  @override
  void initState() {
    super.initState();
    final patient = ref.read(authControllerProvider).value;
    if (patient != null) {
      _nameController.text = patient.fullName;
      _phoneController.text = patient.phone;
      _bloodGroup = patient.bloodGroup.isEmpty ? 'O+' : patient.bloodGroup;
      _gender = patient.gender ?? 'Prefer not to say';
      _dateOfBirth = patient.dateOfBirth;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _allergiesController.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateOfBirth ?? DateTime(1995, 1, 1),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (picked != null && mounted) {
      setState(() => _dateOfBirth = picked);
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
      if (bytes.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Selected image file is empty.'),
            backgroundColor: AppColors.error,
          ),
        );
        return;
      }
      if (bytes.length > 2 * 1024 * 1024) {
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
        const SnackBar(content: Text('Profile photo uploaded.')),
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() {
        _pendingAvatarBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message ??
                'Unable to access camera or photos. Check device permissions.',
          ),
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
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _pendingAvatarBytes = null;
        _isUploadingPhoto = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not upload profile photo. Please try again.'),
          backgroundColor: AppColors.error,
        ),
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

  Future<void> _openPhotoSheet(bool hasUploadedPhoto) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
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
                const SizedBox(height: 10),
                ListTile(
                  leading: const Icon(LucideIcons.image),
                  title: const Text('Choose from Gallery'),
                  subtitle: const Text('Select a photo from your device'),
                  onTap: () => Navigator.of(sheetCtx).pop('gallery'),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.camera),
                  title: const Text('Take a Photo'),
                  subtitle: const Text('Capture a new photo with your camera'),
                  onTap: () => Navigator.of(sheetCtx).pop('camera'),
                ),
                if (hasUploadedPhoto)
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
        );
      },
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

  Future<void> _openGenderSheet() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select gender',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                for (final option in _genderOptions)
                  ListTile(
                    title: Text(option),
                    trailing: _gender == option
                        ? Icon(Icons.check_rounded, color: primaryColor)
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(option),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      setState(() => _gender = chosen);
    }
  }

  Future<void> _openBloodGroupSheet() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select blood group',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    for (final bg in _bloodGroups)
                      ChoiceChip(
                        label: Text(bg),
                        selected: _bloodGroup == bg,
                        side: BorderSide(
                          color: _bloodGroup == bg ? primaryColor : borderColor,
                        ),
                        onSelected: (_) => Navigator.of(sheetCtx).pop(bg),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      setState(() => _bloodGroup = chosen);
    }
  }

  Future<void> _openCountryCodeSheet() async {
    final chosen = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        final primaryColor = Theme.of(sheetCtx).colorScheme.primary;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select country code',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                for (final item in _countryCodes)
                  ListTile(
                    title: Text(item.country),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          item.dialCode,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        if (_dialCode == item.dialCode) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.check_rounded, color: primaryColor),
                        ],
                      ],
                    ),
                    onTap: () => Navigator.of(sheetCtx).pop(item.dialCode),
                  ),
              ],
            ),
          ),
        );
      },
    );
    if (chosen != null && mounted) {
      setState(() => _dialCode = chosen);
    }
  }

  Future<void> _save({bool skip = false}) async {
    if (!skip && !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _isSubmitting = true);
    try {
      final rawName = _nameController.text.trim();
      final effectiveName =
          rawName.length >= 2 ? rawName : 'Alex Morgan';
      final rawPhone = _phoneController.text.trim();
      final fullPhone = rawPhone.isEmpty
          ? ''
          : (rawPhone.startsWith('+') ? rawPhone : '$_dialCode $rawPhone');
      final allergies = _allergiesController.text
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();

      await ref.read(authControllerProvider.notifier).updateProfile(
            fullName: effectiveName,
            phone: fullPhone,
            bloodGroup: _bloodGroup,
            allergies: allergies,
            dateOfBirth: _dateOfBirth,
            gender: _gender,
          );
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textTheme = Theme.of(context).textTheme;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final patient = ref.watch(authControllerProvider).value;
    final hasUploadedPhoto =
        _pendingAvatarBytes != null || (patient?.avatarUrl?.isNotEmpty ?? false);

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const HealoraBrandHeader(),
                        TextButton(
                          key: const Key('completeProfileSkipTopButton'),
                          onPressed: (_isSubmitting || _isUploadingPhoto)
                              ? null
                              : () => _save(skip: true),
                          child: Text(
                            'Skip',
                            style: TextStyle(
                              color: subtleText,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    Text.rich(
                      TextSpan(
                        style: textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                        children: [
                          const TextSpan(text: 'Complete your '),
                          TextSpan(
                            text: 'profile',
                            style: TextStyle(color: primaryColor),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Help personalize your care experience with a few quick details.',
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Center(
                      child: InkWell(
                        key: const Key('completeProfilePhotoButton'),
                        customBorder: const CircleBorder(),
                        onTap: (_isSubmitting || _isUploadingPhoto)
                            ? null
                            : () => _openPhotoSheet(hasUploadedPhoto),
                        child: Stack(
                          children: [
                            PatientAvatar(
                              avatarUrl: patient?.avatarUrl,
                              previewBytes: _pendingAvatarBytes,
                              fallbackIcon: LucideIcons.user,
                              radius: 40,
                              backgroundColor: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : AppColors.primaryContainer,
                              foregroundColor: primaryColor,
                            ),
                            if (_isUploadingPhoto)
                              Positioned.fill(
                                child: Container(
                                  decoration: const BoxDecoration(
                                    color: Colors.black45,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Center(
                                    child: SizedBox(
                                      width: 24,
                                      height: 24,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.4,
                                        color: Colors.white,
                                      ),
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
                                  Icons.camera_alt_outlined,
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
                    const SizedBox(height: 6),
                    Text(
                      _isUploadingPhoto
                          ? 'Uploading profile photo...'
                          : hasUploadedPhoto
                              ? 'Profile photo uploaded • Tap to change'
                              : 'Add profile photo (optional)',
                      textAlign: TextAlign.center,
                      style: textTheme.labelSmall?.copyWith(color: subtleText),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      key: const Key('completeProfileNameField'),
                      controller: _nameController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Full name',
                        prefixIcon: Icon(LucideIcons.user, size: 19),
                      ),
                      validator: (v) => (v?.trim().length ?? 0) < 2
                          ? 'Full name is required.'
                          : null,
                    ),
                    if (patient != null && patient.email.isNotEmpty) ...[
                      const SizedBox(height: 12),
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
                                color: isDark
                                    ? const Color(0xFF143524)
                                    : AppColors.successBg,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Verified',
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
                      ),
                    ],
                    const SizedBox(height: 12),
                    InkWell(
                      key: const Key('completeProfileDobField'),
                      onTap: _pickDob,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Date of birth (optional)',
                          prefixIcon: Icon(LucideIcons.calendar, size: 19),
                          suffixIcon: Icon(Icons.chevron_right_rounded),
                        ),
                        child: Text(
                          _dateOfBirth == null
                              ? 'Select date'
                              : DateFormatters.shortDate(_dateOfBirth!),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      key: const Key('completeProfileGenderField'),
                      onTap: _openGenderSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Gender (optional)',
                          prefixIcon: Icon(LucideIcons.users, size: 19),
                          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                        child: Text(_gender),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        InkWell(
                          key: const Key('completeProfileCountryCodeButton'),
                          onTap: _openCountryCodeSheet,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            height: 56,
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: borderColor),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _dialCode,
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: subtleText,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            key: const Key('completeProfilePhoneField'),
                            controller: _phoneController,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Phone number (optional)',
                              hintText: '512 555 0100',
                              prefixIcon: Icon(LucideIcons.phone, size: 18),
                            ),
                            validator: (v) {
                              final s = v?.trim() ?? '';
                              if (s.isNotEmpty && s.length < 7) {
                                return 'Enter a valid phone number.';
                              }
                              return null;
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InkWell(
                      key: const Key('completeProfileBloodGroupField'),
                      onTap: _openBloodGroupSheet,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: const InputDecoration(
                          labelText: 'Blood group (optional)',
                          prefixIcon: Icon(Icons.bloodtype_outlined, size: 19),
                          suffixIcon: Icon(Icons.keyboard_arrow_down_rounded),
                        ),
                        child: Text(_bloodGroup),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      key: const Key('completeProfileAllergiesField'),
                      controller: _allergiesController,
                      decoration: const InputDecoration(
                        labelText: 'Known allergies (optional)',
                        hintText: 'e.g., Penicillin, Peanuts',
                        prefixIcon:
                            Icon(Icons.warning_amber_outlined, size: 19),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3E3A)
                            : AppColors.primaryContainer,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LucideIcons.shieldCheck,
                            size: 18,
                            color: primaryColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Your profile stays private. Demo data is stored locally only.',
                              style: textTheme.bodySmall?.copyWith(
                                color: primaryColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      key: const Key('completeProfileSaveButton'),
                      style: FilledButton.styleFrom(
                        backgroundColor: primaryColor,
                        foregroundColor:
                            isDark ? AppColors.darkBackground : Colors.white,
                      ),
                      onPressed: (_isSubmitting || _isUploadingPhoto)
                          ? null
                          : () => _save(),
                      child: _isSubmitting
                          ? SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: isDark
                                    ? AppColors.darkBackground
                                    : Colors.white,
                              ),
                            )
                          : const Text('Complete Profile'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('completeProfileSkipBottomButton'),
                      onPressed: (_isSubmitting || _isUploadingPhoto)
                          ? null
                          : () => _save(skip: true),
                      child: Text(
                        'Skip for now',
                        style: TextStyle(color: subtleText),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
