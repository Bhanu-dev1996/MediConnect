import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

/// Opens the complete Figma Profile Picture management flow:
/// Source picker (Gallery / Camera / View / Remove) -> Validation ->
/// Adjust Photo (pan/zoom/rotate) -> Preview ("Looking good!") ->
/// Upload with progress & retry/offline/permission error handling.
Future<void> openProfilePhotoFlow(
  BuildContext context,
  WidgetRef ref, {
  required Patient patient,
}) async {
  final hasPhoto = patient.avatarUrl != null && patient.avatarUrl!.isNotEmpty;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final isWide = MediaQuery.of(context).size.width >= 640;

  String? action;
  if (isWide) {
    action = await showDialog<String>(
      context: context,
      builder: (dlgCtx) => _PhotoSourceTabletDialog(
        patient: patient,
        hasPhoto: hasPhoto,
      ),
    );
  } else {
    action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => _PhotoSourceBottomSheet(
        patient: patient,
        hasPhoto: hasPhoto,
      ),
    );
  }

  if (!context.mounted || action == null) return;

  if (action == 'view' && hasPhoto) {
    await _showViewCurrentPhotoDialog(context, patient: patient);
    return;
  }

  if (action == 'remove' && hasPhoto) {
    await _showRemovePhotoConfirmation(context, ref, patient: patient);
    return;
  }

  if (action == 'camera' || action == 'gallery') {
    final source =
        action == 'camera' ? ImageSource.camera : ImageSource.gallery;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _ProfilePhotoEditorFlowScreen(
          initialSource: source,
          patient: patient,
        ),
      ),
    );
  }
}

class _PhotoSourceBottomSheet extends StatelessWidget {
  const _PhotoSourceBottomSheet({
    required this.patient,
    required this.hasPhoto,
  });

  final Patient patient;
  final bool hasPhoto;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final iconBg = isDark ? const Color(0xFF0F3B36) : const Color(0xFFE6F7F4);
    final initials = patient.firstName.isNotEmpty
        ? patient.firstName[0].toUpperCase()
        : 'A';

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                PatientAvatar(
                  radius: 22,
                  avatarUrl: patient.avatarUrl,
                  fallbackInitials: initials,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Change Profile Picture',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        patient.fullName,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            _SourceTile(
              icon: LucideIcons.camera,
              iconColor: primaryColor,
              iconBg: iconBg,
              title: 'Take Photo',
              subtitle: 'Capture a new photo with your camera',
              onTap: () => Navigator.of(context).pop('camera'),
            ),
            const SizedBox(height: 8),
            _SourceTile(
              icon: LucideIcons.image,
              iconColor: primaryColor,
              iconBg: iconBg,
              title: 'Choose from Gallery',
              subtitle: 'Pick a JPG, PNG, or WebP photo from your device',
              onTap: () => Navigator.of(context).pop('gallery'),
            ),
            if (hasPhoto) ...[
              const SizedBox(height: 8),
              _SourceTile(
                icon: LucideIcons.eye,
                iconColor: primaryColor,
                iconBg: iconBg,
                title: 'View Current Photo',
                subtitle: 'Inspect your active profile avatar',
                onTap: () => Navigator.of(context).pop('view'),
              ),
              const SizedBox(height: 8),
              _SourceTile(
                icon: LucideIcons.trash2,
                iconColor: AppColors.error,
                iconBg: isDark
                    ? const Color(0xFF3A181B)
                    : AppColors.errorBg,
                title: 'Remove Current Photo',
                subtitle: 'Revert to your account initials',
                titleColor: AppColors.error,
                onTap: () => Navigator.of(context).pop('remove'),
              ),
            ],
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
                minimumSize: const Size.fromHeight(46),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotoSourceTabletDialog extends StatelessWidget {
  const _PhotoSourceTabletDialog({
    required this.patient,
    required this.hasPhoto,
  });

  final Patient patient;
  final bool hasPhoto;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final iconBg = isDark ? const Color(0xFF0F3B36) : const Color(0xFFE6F7F4);
    final initials = patient.firstName.isNotEmpty
        ? patient.firstName[0].toUpperCase()
        : 'A';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  PatientAvatar(
                    radius: 26,
                    avatarUrl: patient.avatarUrl,
                    fallbackInitials: initials,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Profile Picture',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          patient.fullName,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: _SourceTile(
                      icon: LucideIcons.camera,
                      iconColor: primaryColor,
                      iconBg: iconBg,
                      title: 'Take Photo',
                      onTap: () => Navigator.of(context).pop('camera'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SourceTile(
                      icon: LucideIcons.image,
                      iconColor: primaryColor,
                      iconBg: iconBg,
                      title: 'Gallery',
                      onTap: () => Navigator.of(context).pop('gallery'),
                    ),
                  ),
                ],
              ),
              if (hasPhoto) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _SourceTile(
                        icon: LucideIcons.eye,
                        iconColor: primaryColor,
                        iconBg: iconBg,
                        title: 'View Photo',
                        onTap: () => Navigator.of(context).pop('view'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _SourceTile(
                        icon: LucideIcons.trash2,
                        iconColor: AppColors.error,
                        iconBg: isDark
                            ? const Color(0xFF3A181B)
                            : AppColors.errorBg,
                        title: 'Remove',
                        titleColor: AppColors.error,
                        onTap: () => Navigator.of(context).pop('remove'),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SourceTile extends StatelessWidget {
  const _SourceTile({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    this.subtitle,
    this.titleColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String? subtitle;
  final Color? titleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: iconColor),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                    ),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontSize: 11.5,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurfaceVariant,
                          ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _showViewCurrentPhotoDialog(
  BuildContext context, {
  required Patient patient,
}) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.black,
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  patient.fullName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
            child: PatientAvatar(
              radius: 110,
              avatarUrl: patient.avatarUrl,
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _showRemovePhotoConfirmation(
  BuildContext context,
  WidgetRef ref, {
  required Patient patient,
}) async {
  bool isRemoving = false;
  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: false,
    isDismissible: false,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    PatientAvatar(
                      radius: 34,
                      avatarUrl: patient.avatarUrl,
                    ),
                    if (isRemoving)
                      const CircleAvatar(
                        radius: 34,
                        backgroundColor: Colors.black45,
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  isRemoving
                      ? 'Removing profile picture...'
                      : 'Remove profile picture?',
                  textAlign: TextAlign.center,
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Your avatar will revert to your initials across Healora.',
                  textAlign: TextAlign.center,
                  style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                        color: subtleText,
                      ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isRemoving
                      ? null
                      : () async {
                          setSheetState(() => isRemoving = true);
                          try {
                            await ref
                                .read(authControllerProvider.notifier)
                                .removeProfileAvatar();
                            if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Profile picture removed'),
                                ),
                              );
                            }
                          } on AppException catch (e) {
                            if (sheetCtx.mounted) {
                              setSheetState(() => isRemoving = false);
                            }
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
                  child: Text(isRemoving ? 'Removing Photo...' : 'Remove Photo'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed:
                      isRemoving ? null : () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Keep Photo'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

enum _EditorStage {
  picking,
  permissionError,
  adjust,
  preview,
  uploading,
  uploadFailed,
}

class _ProfilePhotoEditorFlowScreen extends ConsumerStatefulWidget {
  const _ProfilePhotoEditorFlowScreen({
    required this.initialSource,
    required this.patient,
  });

  final ImageSource initialSource;
  final Patient patient;

  @override
  ConsumerState<_ProfilePhotoEditorFlowScreen> createState() =>
      _ProfilePhotoEditorFlowScreenState();
}

class _ProfilePhotoEditorFlowScreenState
    extends ConsumerState<_ProfilePhotoEditorFlowScreen> {
  final _imagePicker = ImagePicker();
  final _cropKey = GlobalKey();
  final _transformController = TransformationController();

  _EditorStage _stage = _EditorStage.picking;
  ImageSource _activeSource = ImageSource.gallery;
  Uint8List? _rawBytes;
  Uint8List? _croppedBytes;
  String _filename = 'avatar.png';
  int _quarterTurns = 0;
  double _zoom = 1.0;
  String? _errorTitle;
  String? _errorBody;
  double _uploadProgress = 0.25;

  @override
  void initState() {
    super.initState();
    _activeSource = widget.initialSource;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _pickImage(_activeSource);
    });
  }

  @override
  void dispose() {
    _transformController.dispose();
    super.dispose();
  }

  bool _isSupportedImageBytes(Uint8List bytes) {
    if (bytes.length >= 3 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return true;
    }
    if (bytes.length >= 8 &&
        bytes[0] == 0x89 &&
        bytes[1] == 0x50 &&
        bytes[2] == 0x4E &&
        bytes[3] == 0x47) {
      return true;
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return true;
    }
    return false;
  }

  Future<void> _showValidationDialog({
    required String title,
    required String body,
  }) async {
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                LucideIcons.imageOff,
                color: AppColors.error,
                size: 24,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(dlgCtx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              body,
              textAlign: TextAlign.center,
              style: Theme.of(dlgCtx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(dlgCtx).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(dlgCtx).pop(true),
                child: const Text('Choose Another Photo'),
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(dlgCtx).pop(false),
                child: const Text('Cancel'),
              ),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    if (retry == true) {
      await _pickImage(_activeSource);
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    setState(() {
      _activeSource = source;
      _stage = _EditorStage.picking;
      _errorTitle = null;
      _errorBody = null;
    });
    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );
      if (!mounted) return;
      if (picked == null) {
        if (_rawBytes == null) {
          Navigator.of(context).pop();
        } else {
          setState(() => _stage = _EditorStage.adjust);
        }
        return;
      }

      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      if (bytes.isEmpty || !_isSupportedImageBytes(bytes)) {
        await _showValidationDialog(
          title: 'Unsupported image',
          body: 'Please select a valid JPG, PNG, or WebP photo.',
        );
        return;
      }

      if (bytes.length > 2 * 1024 * 1024) {
        await _showValidationDialog(
          title: 'This photo is too large',
          body: 'Please choose an image smaller than 2 MB.',
        );
        return;
      }

      _transformController.value = Matrix4.identity();
      setState(() {
        _rawBytes = bytes;
        _croppedBytes = null;
        _filename = picked.name.isNotEmpty ? picked.name : 'avatar.png';
        _quarterTurns = 0;
        _zoom = 1.0;
        _stage = _EditorStage.adjust;
      });
    } on PlatformException catch (e) {
      if (!mounted) return;
      final isCamera = source == ImageSource.camera;
      setState(() {
        _stage = _EditorStage.permissionError;
        _errorTitle = isCamera
            ? 'Camera access unavailable'
            : 'Unable to access photos';
        _errorBody = e.message ??
            (isCamera
                ? 'Allow camera access in device settings to capture a photo, or choose an image from your gallery.'
                : 'Allow photo library access in device settings to select a profile picture.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _EditorStage.permissionError;
        _errorTitle = 'Unable to access media';
        _errorBody = 'Please try again or choose another image source.';
      });
    }
  }

  void _resetAdjustments() {
    setState(() {
      _quarterTurns = 0;
      _zoom = 1.0;
      _transformController.value = Matrix4.identity();
    });
  }

  void _setZoom(double newZoom) {
    final clamped = newZoom.clamp(1.0, 2.5);
    setState(() {
      _zoom = clamped;
      _transformController.value = Matrix4.identity()..scale(clamped);
    });
  }

  Future<void> _captureCroppedAndPreview() async {
    try {
      final boundary =
          _cropKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        setState(() {
          _croppedBytes = _rawBytes;
          _stage = _EditorStage.preview;
        });
        return;
      }
      final targetRatio = (512.0 / boundary.size.width).clamp(1.0, 3.0);
      final image = await boundary.toImage(pixelRatio: targetRatio);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      final pngBytes = byteData?.buffer.asUint8List();
      if (!mounted) return;
      if (pngBytes == null || pngBytes.isEmpty) {
        setState(() {
          _croppedBytes = _rawBytes;
          _stage = _EditorStage.preview;
        });
        return;
      }
      setState(() {
        _croppedBytes = pngBytes;
        _filename = 'profile_avatar.png';
        _stage = _EditorStage.preview;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _croppedBytes = _rawBytes;
        _stage = _EditorStage.preview;
      });
    }
  }

  Future<void> _uploadCroppedPhoto() async {
    final bytes = _croppedBytes ?? _rawBytes;
    if (bytes == null) return;
    setState(() {
      _stage = _EditorStage.uploading;
      _uploadProgress = 0.35;
      _errorBody = null;
    });
    try {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      if (mounted) setState(() => _uploadProgress = 0.72);
      await ref.read(authControllerProvider.notifier).uploadProfileAvatar(
            bytes: bytes,
            filename: _filename,
          );
      if (!mounted) return;
      setState(() => _uploadProgress = 1.0);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile picture updated successfully')),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _stage = _EditorStage.uploadFailed;
        _errorTitle = 'Upload failed';
        _errorBody = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _EditorStage.uploadFailed;
        _errorTitle = 'Upload failed';
        _errorBody =
            'Could not upload your profile picture. Check your connection and retry.';
      });
    }
  }

  Future<void> _confirmDiscard() async {
    if (_rawBytes == null || _stage == _EditorStage.uploading) {
      Navigator.of(context).pop();
      return;
    }
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final discard = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: false,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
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
                  color: isDark ? const Color(0xFF3A2B12) : AppColors.warningBg,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  LucideIcons.triangleAlert,
                  color: AppColors.warningText,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                'Discard this photo?',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Your selected profile picture has not been saved yet.',
                textAlign: TextAlign.center,
                style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () => Navigator.of(sheetCtx).pop(false),
                child: const Text('Keep Editing'),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                  onPressed: () => Navigator.of(sheetCtx).pop(true),
                  child: const Text('Discard Photo'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (discard == true && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;

    if (_stage == _EditorStage.picking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_stage == _EditorStage.permissionError) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile Picture')),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.errorBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      _activeSource == ImageSource.camera
                          ? LucideIcons.cameraOff
                          : LucideIcons.imageOff,
                      color: AppColors.error,
                      size: 28,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _errorTitle ?? 'Permission required',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _errorBody ?? '',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 22),
                  FilledButton.icon(
                    onPressed: () => _pickImage(
                      _activeSource == ImageSource.camera
                          ? ImageSource.gallery
                          : ImageSource.gallery,
                    ),
                    icon: const Icon(LucideIcons.image, size: 18),
                    label: Text(
                      _activeSource == ImageSource.camera
                          ? 'Choose from Gallery'
                          : 'Try Again',
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    if (_stage == _EditorStage.adjust && _rawBytes != null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0B141A),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0B141A),
          foregroundColor: Colors.white,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _confirmDiscard,
          ),
          title: const Text('Adjust Photo'),
          actions: [
            TextButton(
              onPressed: _resetAdjustments,
              child: const Text(
                'Reset',
                style: TextStyle(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          RepaintBoundary(
                            key: _cropKey,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                color: Colors.black,
                                child: InteractiveViewer(
                                  transformationController: _transformController,
                                  minScale: 1.0,
                                  maxScale: 3.0,
                                  child: Center(
                                    child: RotatedBox(
                                      quarterTurns: _quarterTurns,
                                      child: Image.memory(
                                        _rawBytes!,
                                        fit: BoxFit.cover,
                                        width: double.infinity,
                                        height: double.infinity,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size.infinite,
                              painter: _CircleCropOverlayPainter(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Move and zoom to fit your face cleanly inside the circle.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _AdjustControlBtn(
                      icon: LucideIcons.rotateCcw,
                      onTap: () => setState(
                        () => _quarterTurns = (_quarterTurns + 3) % 4,
                      ),
                    ),
                    const SizedBox(width: 12),
                    _AdjustControlBtn(
                      icon: LucideIcons.rotateCw,
                      onTap: () => setState(
                        () => _quarterTurns = (_quarterTurns + 1) % 4,
                      ),
                    ),
                    const SizedBox(width: 12),
                    _AdjustControlBtn(
                      icon: LucideIcons.zoomOut,
                      onTap: () => _setZoom(_zoom - 0.25),
                    ),
                    const SizedBox(width: 12),
                    _AdjustControlBtn(
                      icon: LucideIcons.zoomIn,
                      onTap: () => _setZoom(_zoom + 0.25),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.secondary,
                      foregroundColor: const Color(0xFF0B141A),
                    ),
                    onPressed: _captureCroppedAndPreview,
                    child: const Text('Continue'),
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: _confirmDiscard,
                    child: const Text(
                      'Cancel',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_stage == _EditorStage.preview) {
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: _confirmDiscard,
          ),
          title: const Text('Preview Photo'),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Center(
                  child: PatientAvatar(
                    radius: 62,
                    previewBytes: _croppedBytes ?? _rawBytes,
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Looking good!',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Preview how your profile picture will appear across Healora.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 22),
                Card(
                  child: ListTile(
                    leading: PatientAvatar(
                      radius: 22,
                      previewBytes: _croppedBytes ?? _rawBytes,
                    ),
                    title: Text(
                      widget.patient.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(widget.patient.email),
                    trailing: Text(
                      'Preview',
                      style: TextStyle(
                        color: primaryColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _uploadCroppedPhoto,
                  child: const Text('Save Profile Picture'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () =>
                            setState(() => _stage = _EditorStage.adjust),
                        child: const Text('Adjust Again'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickImage(_activeSource),
                        child: const Text('Choose Another Photo'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_stage == _EditorStage.uploading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Upload Photo')),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  alignment: Alignment.center,
                  children: [
                    PatientAvatar(
                      radius: 56,
                      previewBytes: _croppedBytes ?? _rawBytes,
                    ),
                    const SizedBox(
                      width: 124,
                      height: 124,
                      child: CircularProgressIndicator(strokeWidth: 3),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  'Updating your profile picture...',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: _uploadProgress,
                    minHeight: 7,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Uploading photo  ${(_uploadProgress * 100).round()}%',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Upload Photo')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: PatientAvatar(
                  radius: 52,
                  previewBytes: _croppedBytes ?? _rawBytes,
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF3A181B) : AppColors.errorBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.error.withValues(alpha: 0.4),
                  ),
                ),
                child: Column(
                  children: [
                    const Icon(
                      LucideIcons.circleAlert,
                      color: AppColors.error,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _errorTitle ?? 'Upload failed',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.error,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _errorBody ?? 'Please try uploading again.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _uploadCroppedPhoto,
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('Retry Upload'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AdjustControlBtn extends StatelessWidget {
  const _AdjustControlBtn({
    required this.icon,
    required this.onTap,
  });

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white24),
        ),
        child: Icon(icon, size: 19, color: Colors.white),
      ),
    );
  }
}

class _CircleCropOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 10;

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(Rect.fromCircle(center: center, radius: radius))
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.5),
    );

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
