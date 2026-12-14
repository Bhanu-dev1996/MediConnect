import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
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

  if (action == 'crop' && hasPhoto) {
    Uint8List? existingBytes;
    final url = patient.avatarUrl!;
    if (url.startsWith('data:image/')) {
      final idx = url.indexOf('base64,');
      if (idx >= 0) {
        try {
          existingBytes = base64Decode(url.substring(idx + 7));
        } catch (_) {}
      }
    } else if (url.startsWith('http://') || url.startsWith('https://')) {
      try {
        final resp = await Dio().get<List<int>>(
          url,
          options: Options(responseType: ResponseType.bytes),
        );
        if (resp.data != null && resp.data!.isNotEmpty) {
          existingBytes = Uint8List.fromList(resp.data!);
        }
      } catch (_) {}
    }

    if (!context.mounted) return;
    if (existingBytes != null) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          fullscreenDialog: true,
          builder: (_) => _ProfilePhotoEditorFlowScreen(
            initialSource: ImageSource.gallery,
            patient: patient,
            initialBytes: existingBytes,
          ),
        ),
      );
    } else {
      await _showViewCurrentPhotoDialog(context, patient: patient);
    }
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
    final tileBg = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF8FAFC);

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
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 16),
            _SheetOptionRow(
              icon: LucideIcons.camera,
              iconColor: primaryColor,
              backgroundColor: tileBg,
              borderColor: borderColor.withValues(alpha: 0.7),
              title: 'Take Photo',
              onTap: () => Navigator.of(context).pop('camera'),
            ),
            const SizedBox(height: 10),
            _SheetOptionRow(
              icon: LucideIcons.image,
              iconColor: primaryColor,
              backgroundColor: tileBg,
              borderColor: borderColor.withValues(alpha: 0.7),
              title: 'Choose from Gallery',
              onTap: () => Navigator.of(context).pop('gallery'),
            ),
            if (hasPhoto) ...[
              const SizedBox(height: 10),
              _SheetOptionRow(
                icon: LucideIcons.crop,
                iconColor: primaryColor,
                backgroundColor: tileBg,
                borderColor: borderColor.withValues(alpha: 0.7),
                title: 'Preview and Crop',
                onTap: () => Navigator.of(context).pop('crop'),
              ),
              const SizedBox(height: 10),
              _SheetOptionRow(
                icon: LucideIcons.trash2,
                iconColor: AppColors.error,
                backgroundColor: isDark
                    ? const Color(0xFF3A181B)
                    : const Color(0xFFFEF2F2),
                borderColor: AppColors.error.withValues(alpha: 0.45),
                title: 'Remove Current Photo',
                titleColor: AppColors.error,
                onTap: () => Navigator.of(context).pop('remove'),
              ),
            ],
            const SizedBox(height: 14),
            Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
            const SizedBox(height: 14),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                side: BorderSide(color: borderColor),
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: () => Navigator.of(context).pop(),
              child: const Text(
                'Cancel',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetOptionRow extends StatelessWidget {
  const _SheetOptionRow({
    required this.icon,
    required this.iconColor,
    required this.backgroundColor,
    required this.borderColor,
    required this.title,
    this.titleColor,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color backgroundColor;
  final Color borderColor;
  final String title;
  final Color? titleColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: titleColor,
                ),
              ),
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
                        icon: LucideIcons.crop,
                        iconColor: primaryColor,
                        iconBg: iconBg,
                        title: 'Preview & Crop',
                        onTap: () => Navigator.of(context).pop('crop'),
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
    showDragHandle: true,
    isDismissible: true,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.error.withValues(alpha: 0.45),
                              width: 1.5,
                            ),
                          ),
                          child: PatientAvatar(
                            radius: 34,
                            avatarUrl: patient.avatarUrl,
                          ),
                        ),
                        if (!isRemoving)
                          Positioned(
                            right: 0,
                            bottom: 0,
                            child: Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF3A181B)
                                    : const Color(0xFFFEE2E2),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isDark
                                      ? AppColors.darkSurface
                                      : Colors.white,
                                  width: 2,
                                ),
                              ),
                              child: const Icon(
                                LucideIcons.trash2,
                                size: 12,
                                color: AppColors.error,
                              ),
                            ),
                          )
                        else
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
                      style: Theme.of(sheetCtx).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isRemoving
                          ? 'Restoring your default initials avatar.'
                          : 'Your current photo will be removed and replaced with your default avatar.',
                      textAlign: TextAlign.center,
                      style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            height: 1.45,
                          ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isRemoving)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          foregroundColor: AppColors.error,
                          backgroundColor: isDark
                              ? const Color(0xFF3A181B)
                              : const Color(0xFFFEF2F2),
                          side: BorderSide(
                            color: AppColors.error.withValues(alpha: 0.45),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: null,
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.error,
                              ),
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Removing Photo...',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        ),
                      )
                    else
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: AppColors.error,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () async {
                          setSheetState(() => isRemoving = true);
                          try {
                            await ref
                                .read(authControllerProvider.notifier)
                                .removeProfileAvatar();
                            if (sheetCtx.mounted) {
                              Navigator.of(sheetCtx).pop();
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  behavior: SnackBarBehavior.floating,
                                  backgroundColor: const Color(0xFF0F172A),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  content: const Row(
                                    children: [
                                      Icon(
                                        Icons.check_circle_rounded,
                                        color: Color(0xFF22C55E),
                                        size: 18,
                                      ),
                                      SizedBox(width: 10),
                                      Text('Profile picture removed.'),
                                    ],
                                  ),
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
                        icon: const Icon(LucideIcons.trash2, size: 17),
                        label: const Text(
                          'Remove Photo',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: isRemoving
                          ? null
                          : () => Navigator.of(sheetCtx).pop(),
                      child: const Text(
                        'Keep Photo',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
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
  offline,
}

class _ProfilePhotoEditorFlowScreen extends ConsumerStatefulWidget {
  const _ProfilePhotoEditorFlowScreen({
    required this.initialSource,
    required this.patient,
    this.initialBytes,
  });

  final ImageSource initialSource;
  final Patient patient;
  final Uint8List? initialBytes;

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
    if (widget.initialBytes != null && widget.initialBytes!.isNotEmpty) {
      _rawBytes = widget.initialBytes;
      _stage = _EditorStage.adjust;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _pickImage(_activeSource);
      });
    }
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
    required IconData icon,
    String? supportedFormatsNote,
  }) async {
    final retry = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dlgCtx) {
        final isDark = Theme.of(dlgCtx).brightness == Brightness.dark;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final surfaceAlt =
            isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9);
        final subtleText = Theme.of(dlgCtx).colorScheme.onSurfaceVariant;
        return AlertDialog(
          backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          contentPadding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF3A181B)
                      : AppColors.errorBg,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: AppColors.error,
                  size: 26,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(dlgCtx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: Theme.of(dlgCtx).textTheme.bodySmall?.copyWith(
                      color: subtleText,
                      height: 1.4,
                    ),
              ),
              if (supportedFormatsNote != null) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    supportedFormatsNote,
                    textAlign: TextAlign.center,
                    style: Theme.of(dlgCtx).textTheme.labelSmall?.copyWith(
                          color: subtleText,
                        ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.of(dlgCtx).pop(true),
                  child: const Text(
                    'Choose Another Photo',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(46),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.of(dlgCtx).pop(false),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
          body: 'Please choose a supported image file.',
          icon: LucideIcons.image,
          supportedFormatsNote:
              'Supported formats: JPEG, JPG, PNG, WebP.',
        );
        return;
      }

      if (bytes.length > 2 * 1024 * 1024) {
        await _showValidationDialog(
          title: 'This photo is too large',
          body: 'Choose an image smaller than 2 MB.',
          icon: Icons.broken_image_outlined,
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
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF0F172A),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: const Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: Color(0xFF22C55E),
                size: 18,
              ),
              SizedBox(width: 10),
              Text('Profile picture updated successfully.'),
            ],
          ),
        ),
      );
    } on AppException catch (e) {
      if (!mounted) return;
      if (e.type == AppErrorType.network) {
        setState(() {
          _stage = _EditorStage.offline;
          _errorBody = e.message;
        });
      } else {
        setState(() {
          _stage = _EditorStage.uploadFailed;
          _errorTitle = 'Upload failed';
          _errorBody = e.message;
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _stage = _EditorStage.uploadFailed;
        _errorTitle = 'Upload failed';
        _errorBody =
            "We couldn't update your profile picture. Please try again.";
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
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
        final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
        final textTheme = Theme.of(sheetCtx).textTheme;
        final subtleText = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        return SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF3A181B)
                            : const Color(0xFFFEF2F2),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.error.withValues(alpha: 0.4),
                        ),
                      ),
                      child: const Icon(
                        LucideIcons.triangleAlert,
                        color: AppColors.error,
                        size: 24,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Discard this photo?',
                      textAlign: TextAlign.center,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Your selected profile picture hasn't been saved.",
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: borderColor.withValues(alpha: 0.6)),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: primaryColor,
                        foregroundColor: isDark
                            ? AppColors.darkBackground
                            : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(false),
                      child: const Text(
                        'Keep Editing',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        foregroundColor: AppColors.error,
                        backgroundColor: isDark
                            ? const Color(0xFF3A181B)
                            : const Color(0xFFFEF2F2),
                        side: BorderSide(
                          color: AppColors.error.withValues(alpha: 0.45),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(sheetCtx).pop(true),
                      child: const Text(
                        'Discard Photo',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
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
      final isCamera = _activeSource == ImageSource.camera;
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
      final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
      final badgeColor = isCamera
          ? (isDark ? const Color(0xFF3A181B) : AppColors.errorBg)
          : (isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4));
      final badgeBorderColor = isCamera
          ? AppColors.error.withValues(alpha: 0.45)
          : primaryColor.withValues(alpha: 0.45);
      final iconColor = isCamera ? AppColors.error : primaryColor;

      return Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leadingWidth: 64,
          leading: Padding(
            padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: const Icon(Icons.close_rounded, size: 19),
              ),
            ),
          ),
          title: Text(
            isCamera ? 'Camera Access' : 'Photo Access',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                Center(
                  child: Container(
                    width: 76,
                    height: 76,
                    decoration: BoxDecoration(
                      color: badgeColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: badgeBorderColor),
                    ),
                    child: Icon(
                      isCamera ? LucideIcons.cameraOff : LucideIcons.imageOff,
                      color: iconColor,
                      size: 32,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  isCamera
                      ? 'Camera access unavailable'
                      : 'Unable to access photo.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  isCamera
                      ? 'You can enable camera access in your device settings or choose a photo from your gallery.'
                      : 'The selected photo could not be opened. Please choose another image from your device.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        height: 1.45,
                      ),
                ),
                const Spacer(),
                if (isCamera) ...[
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Open device Settings > Apps > Healora > Permissions to enable Camera access.',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(LucideIcons.settings, size: 18),
                    label: const Text(
                      'Open Settings',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: BorderSide(color: borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _pickImage(ImageSource.gallery),
                    icon: const Icon(LucideIcons.image, size: 18),
                    label: const Text(
                      'Choose from Gallery',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: TextStyle(color: subtleText),
                    ),
                  ),
                ] else ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => _pickImage(ImageSource.gallery),
                    child: const Text(
                      'Choose Another Photo',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      side: BorderSide(color: borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ],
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
          centerTitle: true,
          leadingWidth: 64,
          leading: Padding(
            padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _confirmDiscard,
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFF16232C),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFF233644)),
                ),
                child: const Icon(Icons.close_rounded, size: 19, color: Colors.white),
              ),
            ),
          ),
          title: const Text(
            'Adjust Photo',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 17,
            ),
          ),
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
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: const Color(0xFF1F2D37)),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            RepaintBoundary(
                              key: _cropKey,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Container(
                                  color: Colors.black,
                                  child: InteractiveViewer(
                                    transformationController:
                                        _transformController,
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
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: CustomPaint(
                                  size: Size.infinite,
                                  painter: _CircleCropOverlayPainter(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Move and zoom to fit your photo inside the circle.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _AdjustControlBtn(
                          icon: LucideIcons.rotateCcw,
                          onTap: () => setState(
                            () => _quarterTurns = (_quarterTurns + 3) % 4,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _AdjustControlBtn(
                          icon: LucideIcons.rotateCw,
                          onTap: () => setState(
                            () => _quarterTurns = (_quarterTurns + 1) % 4,
                          ),
                        ),
                        const SizedBox(width: 10),
                        _AdjustControlBtn(
                          icon: LucideIcons.zoomOut,
                          onTap: () => _setZoom(_zoom - 0.25),
                        ),
                        const SizedBox(width: 10),
                        _AdjustControlBtn(
                          icon: LucideIcons.zoomIn,
                          onTap: () => _setZoom(_zoom + 0.25),
                        ),
                        const SizedBox(width: 10),
                        _AdjustControlBtn(
                          icon: Icons.restart_alt_rounded,
                          iconColor: AppColors.secondary,
                          onTap: _resetAdjustments,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
              decoration: const BoxDecoration(
                color: Color(0xFF0B141A),
                border: Border(top: BorderSide(color: Color(0xFF1F2D37))),
              ),
              child: SafeArea(
                top: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: AppColors.secondary,
                          foregroundColor: const Color(0xFF0B141A),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _captureCroppedAndPreview,
                        child: const Text(
                          'Continue',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          backgroundColor: const Color(0xFF16232C),
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Color(0xFF233644)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: _confirmDiscard,
                        child: const Text(
                          'Cancel',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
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

    if (_stage == _EditorStage.offline) {
      final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
      final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
      final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

      return Scaffold(
        appBar: AppBar(
          centerTitle: true,
          leadingWidth: 64,
          leading: Padding(
            padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _confirmDiscard,
              child: Container(
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 20),
              ),
            ),
          ),
          title: const Text(
            'Preview Photo',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        body: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            LucideIcons.wifiOff,
                            size: 18,
                            color: AppColors.warningText,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'No internet connection',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Connect to the internet to update your profile picture.',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: subtleText),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: _uploadCroppedPhoto,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: primaryColor, width: 1.8),
                        ),
                        child: PatientAvatar(
                          radius: 58,
                          previewBytes: _croppedBytes ?? _rawBytes,
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      "Ready when you're online",
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Your cropped photo is preserved locally until you reconnect and confirm.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            height: 1.4,
                          ),
                    ),
                    const Spacer(),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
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
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: null,
                        child: const Text(
                          'Save Profile Picture',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          side: BorderSide(color: borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () =>
                            setState(() => _stage = _EditorStage.adjust),
                        child: const Text(
                          'Adjust Photo',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    }

    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leadingWidth: 64,
        leading: Padding(
          padding: const EdgeInsets.only(left: 16, top: 6, bottom: 6),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => Navigator.of(context).pop(),
            child: Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor),
              ),
              child: const Icon(Icons.arrow_back_rounded, size: 20),
            ),
          ),
        ),
        title: const Text(
          'Preview Photo',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.error,
                              width: 1.8,
                            ),
                          ),
                          child: PatientAvatar(
                            radius: 56,
                            previewBytes: _croppedBytes ?? _rawBytes,
                          ),
                        ),
                        Positioned(
                          right: 2,
                          bottom: 2,
                          child: Container(
                            width: 26,
                            height: 26,
                            decoration: BoxDecoration(
                              color: AppColors.error,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: surfaceColor,
                                width: 2,
                              ),
                            ),
                            child: const Icon(
                              Icons.priority_high_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A181B)
                          : const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: AppColors.error.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.cloud_off_rounded,
                              color: AppColors.error,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _errorTitle ?? 'Upload failed',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.error,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _errorBody ??
                              "We couldn't update your profile picture. Please try again.",
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.errorText,
                              ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Your cropped photo is still ready, and your previous profile picture has not been changed.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: subtleText,
                          height: 1.4,
                        ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 18),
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
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: _uploadCroppedPhoto,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text(
                        'Retry Upload',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        side: BorderSide(color: borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AdjustControlBtn extends StatelessWidget {
  const _AdjustControlBtn({
    required this.icon,
    this.iconColor = Colors.white,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: const Color(0xFF16232C),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF233644)),
        ),
        child: Icon(icon, size: 19, color: iconColor),
      ),
    );
  }
}

class _CircleCropOverlayPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 18;
    final circleRect = Rect.fromCircle(center: center, radius: radius);

    final path = Path()
      ..addRect(Rect.fromLTWH(0, 0, size.width, size.height))
      ..addOval(circleRect)
      ..fillType = PathFillType.evenOdd;

    canvas.drawPath(
      path,
      Paint()..color = Colors.black.withValues(alpha: 0.55),
    );

    canvas.save();
    canvas.clipPath(Path()..addOval(circleRect));
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.28)
      ..strokeWidth = 1;
    final third = (radius * 2) / 3;
    for (var i = 1; i <= 2; i++) {
      final dx = circleRect.left + third * i;
      final dy = circleRect.top + third * i;
      canvas.drawLine(
        Offset(dx, circleRect.top),
        Offset(dx, circleRect.bottom),
        gridPaint,
      );
      canvas.drawLine(
        Offset(circleRect.left, dy),
        Offset(circleRect.right, dy),
        gridPaint,
      );
    }
    canvas.restore();

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.secondary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
