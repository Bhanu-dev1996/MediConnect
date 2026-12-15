import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/data/providers/repository_providers.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/preview_documents_helpers.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';

class EditRecordScreen extends ConsumerStatefulWidget {
  const EditRecordScreen({super.key, required this.recordId});

  final String recordId;

  @override
  ConsumerState<EditRecordScreen> createState() => _EditRecordScreenState();
}

enum _AttachmentBadgeState { existing, readyToUpload, pendingRemoval }

class _EditAttachmentItem {
  const _EditAttachmentItem({
    required this.draft,
    required this.badgeState,
    this.errorBanner,
  });

  final UploadDraftFile draft;
  final _AttachmentBadgeState badgeState;
  final String? errorBanner;

  bool get isPendingRemoval =>
      badgeState == _AttachmentBadgeState.pendingRemoval;

  bool get isReadyToUpload =>
      badgeState == _AttachmentBadgeState.readyToUpload;

  bool get isExisting => badgeState == _AttachmentBadgeState.existing;

  bool get hasError => errorBanner != null && errorBanner!.isNotEmpty;

  _EditAttachmentItem copyWith({
    UploadDraftFile? draft,
    _AttachmentBadgeState? badgeState,
    String? errorBanner,
    bool clearErrorBanner = false,
  }) {
    return _EditAttachmentItem(
      draft: draft ?? this.draft,
      badgeState: badgeState ?? this.badgeState,
      errorBanner:
          clearErrorBanner ? null : (errorBanner ?? this.errorBanner),
    );
  }
}

enum _SaveOverlayStage { none, savingMetadata, uploadingFiles, finalizing }

class _EditRecordScreenState extends ConsumerState<EditRecordScreen> {
  static const int _maxTitleLength = 150;
  static const int _maxNotesLength = 2000;
  static const int _maxTags = 10;
  static const int _maxAttachments = 5;

  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  final _facilityController = TextEditingController();
  final _notesController = TextEditingController();
  final _tagController = TextEditingController();

  RecordCategory _selectedCategory = RecordCategory.labResult;
  DateTime _selectedDate = DateTime.now();
  List<String> _tags = [];
  List<_EditAttachmentItem> _attachments = [];

  MedicalRecord? _baselineRecord;
  String _initialTitle = '';
  RecordCategory _initialCategory = RecordCategory.labResult;
  DateTime _initialDate = DateTime.now();
  String _initialProvider = '';
  String _initialFacility = '';
  String _initialNotes = '';
  List<String> _initialTags = [];
  List<String> _initialAttachmentNames = [];

  bool _initialized = false;
  bool _saving = false;
  _SaveOverlayStage _saveStage = _SaveOverlayStage.none;
  int _uploadingFileIndex = 1;
  int _uploadingFileCount = 1;
  double _uploadProgress = 0.0;

  bool _showSuccessBanner = false;
  bool _showSaveFailureCard = false;
  String? _saveFailureMessage;
  bool _sessionExpired = false;
  bool _concurrentChangePrompted = false;

  String? _titleError;
  String? _dateError;
  String? _tagError;
  String? _lastRemovedAttachmentId;
  bool _showRemovedUndoBanner = false;

  late DateTime _lastUpdatedTimestamp;
  Timer? _undoBannerTimer;
  Timer? _successBannerTimer;

  @override
  void initState() {
    super.initState();
    _lastUpdatedTimestamp = DateTime.now();
  }

  @override
  void dispose() {
    _undoBannerTimer?.cancel();
    _successBannerTimer?.cancel();
    _titleController.dispose();
    _providerController.dispose();
    _facilityController.dispose();
    _notesController.dispose();
    _tagController.dispose();
    super.dispose();
  }

  void _initFromRecord(MedicalRecord record) {
    final parsed = _parseNotesAndTags(record.summary);
    final parsedAttachments = _parseExistingAttachments(record);

    _baselineRecord = record;
    _initialTitle = record.title.trim();
    _initialCategory = record.category;
    _initialDate = DateTime(
      record.recordedDate.year,
      record.recordedDate.month,
      record.recordedDate.day,
    );
    _initialProvider = record.providerName.trim();
    _initialFacility = record.facilityName.trim();
    _initialNotes = parsed.notes;
    _initialTags = List<String>.from(parsed.tags);
    _initialAttachmentNames = parsedAttachments.map((e) => e.draft.name).toList();

    _titleController.text = _initialTitle;
    _selectedCategory = _initialCategory;
    _selectedDate = _initialDate;
    _providerController.text = _initialProvider;
    _facilityController.text = _initialFacility;
    _notesController.text = _initialNotes;
    _tags = List<String>.from(_initialTags);
    _attachments = parsedAttachments;
    _lastUpdatedTimestamp = record.recordedDate;

    _titleError = null;
    _dateError = null;
    _tagError = null;
    _initialized = true;
  }

  ({String notes, List<String> tags}) _parseNotesAndTags(String rawSummary) {
    var working = rawSummary.trim();
    final tags = <String>[];

    const marker = '• Tags:';
    final markerIdx = working.lastIndexOf(marker);
    if (markerIdx != -1) {
      final rawTags = working.substring(markerIdx + marker.length).trim();
      working = working.substring(0, markerIdx).trim();
      for (final part in rawTags.split(',')) {
        final cleaned = part.trim();
        if (cleaned.isNotEmpty &&
            !tags.any((t) => t.toLowerCase() == cleaned.toLowerCase())) {
          tags.add(cleaned);
        }
      }
    }

    return (notes: working, tags: tags.take(_maxTags).toList());
  }

  List<_EditAttachmentItem> _parseExistingAttachments(MedicalRecord record) {
    if (record.attachments.isNotEmpty) {
      return record.attachments.map((att) {
        return _EditAttachmentItem(
          badgeState: _AttachmentBadgeState.existing,
          draft: UploadDraftFile(
            id: att.id,
            name: att.originalFilename,
            extensionLabel: att.extensionLabel,
            sizeMb: att.sizeMb.clamp(0.05, 50.0),
            pageCount: att.isPdf ? 2 : 1,
            sourceLabel: 'Existing',
          ),
        );
      }).toList();
    }

    final label = (record.attachmentLabel ?? '').trim();
    if (label.isEmpty) {
      return [
        _EditAttachmentItem(
          badgeState: _AttachmentBadgeState.existing,
          draft: UploadDraftFile(
            id: 'existing-0',
            name: '${record.title.trim().replaceAll(' ', '_').toLowerCase()}.pdf',
            extensionLabel: 'PDF',
            sizeMb: 2.2,
            pageCount: 2,
            sourceLabel: 'Existing',
          ),
        ),
      ];
    }

    final names = label
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    if (names.isEmpty) return [];

    return List.generate(names.length, (index) {
      final fileName = names[index];
      final ext = _extractExtension(fileName);
      final isPdf = ext == 'PDF';
      return _EditAttachmentItem(
        badgeState: _AttachmentBadgeState.existing,
        draft: UploadDraftFile(
          id: 'existing-$index-${fileName.hashCode}',
          name: fileName,
          extensionLabel: ext,
          sizeMb: isPdf ? 2.2 : 0.85,
          pageCount: isPdf ? 2 : 1,
          sourceLabel: 'Existing',
        ),
      );
    });
  }

  String _extractExtension(String name) {
    final dot = name.lastIndexOf('.');
    if (dot == -1 || dot == name.length - 1) return 'PDF';
    return name.substring(dot + 1).toUpperCase();
  }

  String _composeSummary(String notes, List<String> tags) {
    final cleanNotes = notes.trim();
    if (tags.isEmpty) {
      return cleanNotes;
    }
    final joinedTags = tags.join(', ');
    if (cleanNotes.isEmpty) {
      return '• Tags: $joinedTags';
    }
    return '$cleanNotes • Tags: $joinedTags';
  }

  List<_EditAttachmentItem> get _validActiveAttachments => _attachments
      .where((item) => !item.isPendingRemoval && !item.hasError)
      .toList();

  int get _activeAttachmentCount => _validActiveAttachments.length;

  int get _newAttachmentCount => _attachments
      .where((item) => item.isReadyToUpload && !item.hasError)
      .length;

  int get _removedAttachmentCount =>
      _attachments.where((item) => item.isPendingRemoval).length;

  bool get _isMinimumAttachmentViolated => _activeAttachmentCount == 0;

  bool get _hasBlockingValidationError =>
      _titleController.text.trim().isEmpty ||
      _isFutureDate(_selectedDate) ||
      _isMinimumAttachmentViolated;

  bool get _hasChanges {
    if (!_initialized) return false;
    if (_titleController.text.trim() != _initialTitle) return true;
    if (_selectedCategory != _initialCategory) return true;
    if (!_isSameDay(_selectedDate, _initialDate)) return true;
    if (_providerController.text.trim() != _initialProvider) return true;
    if (_facilityController.text.trim() != _initialFacility) return true;
    if (_notesController.text.trim() != _initialNotes) return true;
    if (_tags.length != _initialTags.length) return true;
    for (var i = 0; i < _tags.length; i++) {
      if (_tags[i] != _initialTags[i]) return true;
    }
    final currentNames =
        _validActiveAttachments.map((e) => e.draft.name).toList();
    if (currentNames.length != _initialAttachmentNames.length) return true;
    for (var i = 0; i < currentNames.length; i++) {
      if (currentNames[i] != _initialAttachmentNames[i]) return true;
    }
    return false;
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isFutureDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final check = DateTime(date.year, date.month, date.day);
    return check.isAfter(today);
  }

  bool get _canSave =>
      _hasChanges && !_hasBlockingValidationError && !_saving;

  void _validateTitle(String value) {
    setState(() {
      if (value.trim().isEmpty) {
        _titleError = 'Record title is required and cannot be blank.';
      } else {
        _titleError = null;
      }
    });
  }

  void _addTag() {
    final raw = _tagController.text.trim();
    if (raw.isEmpty) return;

    if (_tags.length >= _maxTags) {
      setState(() {
        _tagError = 'Maximum of 10 tags reached.';
      });
      return;
    }

    final duplicate =
        _tags.any((tag) => tag.toLowerCase() == raw.toLowerCase());
    if (duplicate) {
      setState(() {
        _tagError = 'This tag is already added to this record.';
      });
      return;
    }

    setState(() {
      _tags.add(raw);
      _tagController.clear();
      _tagError = null;
    });
  }

  void _removeTag(String tag) {
    setState(() {
      _tags.remove(tag);
      _tagError = null;
    });
  }

  Future<void> _pickCategory() async {
    final chosen = await _showChangeRecordCategorySheet(
      context,
      current: _selectedCategory,
    );
    if (!mounted || chosen == null) return;
    setState(() => _selectedCategory = chosen);
  }

  Future<void> _pickDate() async {
    final picked = await showSelectRecordDateSheet(
      context,
      initialDate: _selectedDate,
    );
    if (!mounted || picked == null) return;
    setState(() {
      _selectedDate = picked;
      _dateError = _isFutureDate(picked)
          ? 'Record date cannot be in the future.'
          : null;
    });
  }

  Future<void> _openAddFilesSheet({
    AddDocumentsStartMode mode = AddDocumentsStartMode.selector,
  }) async {
    if (_activeAttachmentCount >= _maxAttachments) return;
    final isOffline = ref.read(dashboardOfflineProvider);
    final existingDrafts =
        _validActiveAttachments.map((e) => e.draft).toList();

    final result = await showAddDocumentsSheet(
      context,
      existingFiles: existingDrafts,
      isOffline: isOffline,
      startMode: mode,
    );
    if (!mounted || result == null) return;

    if (result.signInRequested) {
      setState(() => _sessionExpired = true);
      return;
    }
    if (result.acceptedFiles.isEmpty) return;

    final updated = List<_EditAttachmentItem>.from(_attachments);
    for (final file in result.acceptedFiles) {
      final activeNow =
          updated.where((e) => !e.isPendingRemoval && !e.hasError).length;
      if (activeNow >= _maxAttachments) break;

      final existingMatch = updated.any(
        (e) =>
            !e.isPendingRemoval &&
            !e.hasError &&
            e.draft.name.trim().toLowerCase() ==
                file.name.trim().toLowerCase(),
      );
      if (existingMatch) {
        updated.add(
          _EditAttachmentItem(
            draft: file.copyWith(state: UploadFileState.duplicate),
            badgeState: _AttachmentBadgeState.readyToUpload,
            errorBanner:
                'This file appears to be identical to an already attached file.',
          ),
        );
        continue;
      }

      if (file.state == UploadFileState.unsupported) {
        updated.add(
          _EditAttachmentItem(
            draft: file,
            badgeState: _AttachmentBadgeState.readyToUpload,
            errorBanner:
                'Unsupported file format. Upload PDF, JPG, PNG, or HEIC up to 10 MB.',
          ),
        );
        continue;
      }

      if (file.state == UploadFileState.oversize) {
        updated.add(
          _EditAttachmentItem(
            draft: file,
            badgeState: _AttachmentBadgeState.readyToUpload,
            errorBanner:
                'Not enough Healora storage space remaining for this file.',
          ),
        );
        continue;
      }

      updated.add(
        _EditAttachmentItem(
          draft: file.copyWith(state: UploadFileState.ready),
          badgeState: _AttachmentBadgeState.readyToUpload,
        ),
      );
    }

    setState(() => _attachments = updated);
  }

  Future<void> _previewAttachment(_EditAttachmentItem item) async {
    final updatedTurns = await showFullScreenDocumentPreview(
      context,
      file: item.draft,
    );
    if (!mounted || updatedTurns == null) return;
    if (updatedTurns != item.draft.rotationTurns) {
      setState(() {
        final idx = _attachments.indexWhere((e) => e.draft.id == item.draft.id);
        if (idx != -1) {
          _attachments[idx] = _attachments[idx].copyWith(
            draft: _attachments[idx].draft.copyWith(rotationTurns: updatedTurns),
          );
        }
      });
    }
  }

  Future<void> _openAttachmentOptions(int index) async {
    if (index < 0 || index >= _attachments.length) return;
    final item = _attachments[index];
    final action = await _showAttachmentOptionsSheet(
      context,
      file: item.draft,
      canMoveUp: index > 0,
      canMoveDown: index < _attachments.length - 1,
    );
    if (!mounted || action == null) return;

    switch (action) {
      case _AttachmentOptionAction.preview:
        await _previewAttachment(item);
        break;
      case _AttachmentOptionAction.moveUp:
        if (index > 0) {
          setState(() {
            final moved = _attachments.removeAt(index);
            _attachments.insert(index - 1, moved);
          });
        }
        break;
      case _AttachmentOptionAction.moveDown:
        if (index < _attachments.length - 1) {
          setState(() {
            final moved = _attachments.removeAt(index);
            _attachments.insert(index + 1, moved);
          });
        }
        break;
      case _AttachmentOptionAction.remove:
        await _confirmAndRemoveAttachment(item);
        break;
    }
  }

  Future<void> _confirmAndRemoveAttachment(_EditAttachmentItem item) async {
    if (item.hasError) {
      setState(() {
        _attachments.removeWhere((e) => e.draft.id == item.draft.id);
      });
      return;
    }

    final confirmed = await _showRemoveAttachmentDialog(context, file: item.draft);
    if (!mounted || !confirmed) return;

    setState(() {
      if (item.isReadyToUpload) {
        _attachments.removeWhere((e) => e.draft.id == item.draft.id);
        _showRemovedUndoBanner = false;
      } else {
        final idx = _attachments.indexWhere((e) => e.draft.id == item.draft.id);
        if (idx != -1) {
          _attachments[idx] = _attachments[idx].copyWith(
            badgeState: _AttachmentBadgeState.pendingRemoval,
          );
          _lastRemovedAttachmentId = item.draft.id;
          _showRemovedUndoBanner = true;
          _undoBannerTimer?.cancel();
          _undoBannerTimer = Timer(const Duration(seconds: 6), () {
            if (mounted) {
              setState(() => _showRemovedUndoBanner = false);
            }
          });
        }
      }
    });
  }

  void _undoAttachmentRemoval(String attachmentId) {
    setState(() {
      final idx = _attachments.indexWhere((e) => e.draft.id == attachmentId);
      if (idx != -1 && _attachments[idx].isPendingRemoval) {
        _attachments[idx] = _attachments[idx].copyWith(
          badgeState: _AttachmentBadgeState.existing,
        );
      }
      if (_lastRemovedAttachmentId == attachmentId) {
        _showRemovedUndoBanner = false;
      }
    });
  }

  Future<bool> _handleCancelOrBack() async {
    if (_saving) return false;
    if (!_hasChanges) {
      if (mounted) context.pop();
      return true;
    }
    final discard = await _showDiscardChangesDialog(context);
    if (!mounted || !discard) return false;
    context.pop();
    return true;
  }

  Future<void> _handleSavePressed() async {
    FocusScope.of(context).unfocus();

    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _titleError = 'Record title is required and cannot be blank.';
      });
      return;
    }
    if (_isFutureDate(_selectedDate)) {
      setState(() {
        _dateError = 'Record date cannot be in the future.';
      });
      return;
    }
    if (_isMinimumAttachmentViolated || _baselineRecord == null) {
      return;
    }

    final newFilesCount = _newAttachmentCount;
    final removedCount = _removedAttachmentCount;
    if (newFilesCount > 0 || removedCount > 0) {
      final confirmed = await _showConfirmSaveChangesDialog(
        context,
        recordTitle: title,
        addedCount: newFilesCount,
        removedCount: removedCount,
      );
      if (!mounted || !confirmed) return;
    }

    await _executeSave();
  }

  Future<void> _executeSave() async {
    final base = _baselineRecord;
    if (base == null) return;

    setState(() {
      _saving = true;
      _showSaveFailureCard = false;
      _saveFailureMessage = null;
      _saveStage = _SaveOverlayStage.savingMetadata;
      _uploadingFileCount = _newAttachmentCount;
      _uploadingFileIndex = 1;
      _uploadProgress = 0.0;
    });

    try {
      final existingAttIds = base.attachments.map((e) => e.id).toSet();
      final removedIds = _attachments
          .where((item) =>
              item.isPendingRemoval && existingAttIds.contains(item.draft.id))
          .map((e) => e.draft.id)
          .toList();
      final orderedExistingIds = _validActiveAttachments
          .where((item) => existingAttIds.contains(item.draft.id))
          .map((e) => e.draft.id)
          .toList();
      final readyNewAttachments = _validActiveAttachments
          .where((item) => item.isReadyToUpload)
          .toList();
      final newPayloads = List<UploadAttachmentPayload>.generate(
        readyNewAttachments.length,
        (i) {
          final draft = readyNewAttachments[i].draft;
          final ext = draft.extensionLabel.toUpperCase();
          final mimeType = switch (ext) {
            'PDF' => 'application/pdf',
            'PNG' => 'image/png',
            'WEBP' => 'image/webp',
            _ => 'image/jpeg',
          };
          return UploadAttachmentPayload(
            clientAttachmentId: draft.id,
            fileName: draft.name,
            mimeType: mimeType,
            bytes: draft.resolveUploadBytes(),
            displayOrder: orderedExistingIds.length + i,
          );
        },
      );

      if (newPayloads.isEmpty && mounted) {
        setState(() {
          _saveStage = _SaveOverlayStage.finalizing;
        });
      }

      final submissionId = newPayloads.isEmpty
          ? null
          : 'edit-${base.id}-${DateTime.now().millisecondsSinceEpoch}';

      final saved = await ref
          .read(recordsControllerProvider.notifier)
          .patchRecordMetadata(
            recordId: base.id,
            expectedVersion: base.version,
            title: _titleController.text.trim(),
            category: _selectedCategory,
            recordDate: _selectedDate,
            doctorName: _providerController.text.trim(),
            facilityName: _facilityController.text.trim(),
            notes: _notesController.text.trim(),
            tags: List<String>.from(_tags),
            attachmentOrderIds:
                orderedExistingIds.isNotEmpty ? orderedExistingIds : null,
            removedAttachmentIds: removedIds,
            newAttachments: newPayloads,
            clientSubmissionId: submissionId,
            onUploadProgress: (fileIndex, totalFiles, progress) {
              if (!mounted) return;
              setState(() {
                _uploadingFileIndex = fileIndex;
                _uploadingFileCount = totalFiles;
                _uploadProgress = progress.clamp(0.0, 1.0);
                if (totalFiles > 0 &&
                    fileIndex >= totalFiles &&
                    progress >= 1.0) {
                  _saveStage = _SaveOverlayStage.finalizing;
                } else {
                  _saveStage = _SaveOverlayStage.uploadingFiles;
                }
              });
            },
          );

      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveStage = _SaveOverlayStage.none;
        _showSuccessBanner = true;
        _lastUpdatedTimestamp = saved.updatedAt ?? DateTime.now();
        _attachments = _attachments
            .where((item) => !item.isPendingRemoval && !item.hasError)
            .map(
              (item) => item.copyWith(
                badgeState: _AttachmentBadgeState.existing,
                draft: item.draft.copyWith(state: UploadFileState.uploaded),
              ),
            )
            .toList();
      });
      _initFromRecord(saved);

      _successBannerTimer?.cancel();
      _successBannerTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          setState(() => _showSuccessBanner = false);
        }
      });
    } on AppException catch (e) {
      if (!mounted) return;
      if (e.type == AppErrorType.conflict) {
        setState(() {
          _saving = false;
          _saveStage = _SaveOverlayStage.none;
        });
        ref.invalidate(recordDetailProvider(widget.recordId));
        final latest = await ref
            .read(medicalRecordRepositoryProvider)
            .getRecordById(widget.recordId);
        if (latest != null && mounted) {
          await _promptConcurrentUpdate(latest);
        }
        return;
      }
      if (e.type == AppErrorType.unauthorized) {
        setState(() {
          _saving = false;
          _saveStage = _SaveOverlayStage.none;
          _sessionExpired = true;
        });
        return;
      }
      setState(() {
        _saving = false;
        _saveStage = _SaveOverlayStage.none;
        _showSaveFailureCard = true;
        _saveFailureMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveStage = _SaveOverlayStage.none;
        _showSaveFailureCard = true;
        _saveFailureMessage =
            'Your changes could not be saved at this moment. Please try again.';
      });
    }
  }

  Future<void> _promptConcurrentUpdate(MedicalRecord latest) async {
    if (_concurrentChangePrompted) return;
    _concurrentChangePrompted = true;
    final choice = await _showConcurrentModificationDialog(context);
    _concurrentChangePrompted = false;
    if (!mounted || choice == null) return;

    if (choice == _ConcurrentChoice.reviewLatest ||
        choice == _ConcurrentChoice.discardMine) {
      setState(() {
        _initFromRecord(latest);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkBackground : const Color(0xFFF6F8FA);
    final isOffline = ref.watch(dashboardOfflineProvider);
    final recordAsync = ref.watch(recordDetailProvider(widget.recordId));

    ref.listen<AsyncValue<MedicalRecord?>>(
      recordDetailProvider(widget.recordId),
      (prev, next) {
        final latest = next.value;
        final prevVal = prev?.value;
        if (latest != null &&
            prevVal != null &&
            _initialized &&
            _hasChanges &&
            !_saving &&
            (latest.title != prevVal.title ||
                latest.summary != prevVal.summary ||
                latest.category != prevVal.category)) {
          _promptConcurrentUpdate(latest);
        }
      },
    );

    if (_sessionExpired) {
      return Scaffold(
        backgroundColor: bgColor,
        body: SafeArea(
          child: Column(
            children: [
              _EditHeader(
                onBack: () => context.pop(),
                onClose: () => context.pop(),
              ),
              Expanded(
                child: _EditTerminalStateCard(
                  icon: LucideIcons.lockKeyhole,
                  iconTint:
                      isDark ? const Color(0xFF431C23) : const Color(0xFFFEE2E2),
                  iconColor:
                      isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                  title: 'Session expired',
                  message:
                      'Your session has expired. Please sign in again to continue editing.',
                  ctaLabel: 'Sign In Again',
                  onPressed: () => context.go('/auth'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleCancelOrBack();
        }
      },
      child: Scaffold(
        backgroundColor: bgColor,
        body: recordAsync.when(
          loading: () => SafeArea(
            child: Column(
              children: [
                _EditHeader(
                  onBack: () => context.pop(),
                  onClose: () => context.pop(),
                ),
                const Expanded(child: _EditRecordSkeleton()),
              ],
            ),
          ),
          error: (_, _) => SafeArea(
            child: Column(
              children: [
                _EditHeader(
                  onBack: () => context.pop(),
                  onClose: () => context.pop(),
                ),
                Expanded(
                  child: _EditTerminalStateCard(
                    icon: LucideIcons.triangleAlert,
                    iconTint: isDark
                        ? const Color(0xFF431C23)
                        : const Color(0xFFFEE2E2),
                    iconColor: isDark
                        ? const Color(0xFFF87171)
                        : const Color(0xFFDC2626),
                    title: 'Medical record unavailable',
                    message:
                        'This record may have been removed or is no longer accessible.',
                    ctaLabel: 'Back to Medical Records',
                    onPressed: () => context.go('/records'),
                  ),
                ),
              ],
            ),
          ),
          data: (record) {
            if (record == null) {
              return SafeArea(
                child: Column(
                  children: [
                    _EditHeader(
                      onBack: () => context.pop(),
                      onClose: () => context.pop(),
                    ),
                    Expanded(
                      child: _EditTerminalStateCard(
                        icon: LucideIcons.triangleAlert,
                        iconTint: isDark
                            ? const Color(0xFF431C23)
                            : const Color(0xFFFEE2E2),
                        iconColor: isDark
                            ? const Color(0xFFF87171)
                            : const Color(0xFFDC2626),
                        title: 'Medical record unavailable',
                        message:
                            'This record may have been removed or is no longer accessible.',
                        ctaLabel: 'Back to Medical Records',
                        onPressed: () => context.go('/records'),
                      ),
                    ),
                  ],
                ),
              );
            }

            if (!_initialized) {
              _initFromRecord(record);
            }

            final size = MediaQuery.sizeOf(context);
            final isLandscape = size.width >= 600 && size.width > size.height;
            final isTablet = size.width >= 768 && !isLandscape;

            return Stack(
              children: [
                SafeArea(
                  child: Column(
                    children: [
                      _EditHeader(
                        onBack: _handleCancelOrBack,
                        onClose: _handleCancelOrBack,
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: EdgeInsets.fromLTRB(
                            isTablet || isLandscape ? 24 : 16,
                            8,
                            isTablet || isLandscape ? 24 : 16,
                            24,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth:
                                    isLandscape ? 1040 : (isTablet ? 760 : 540),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (_showSuccessBanner) ...[
                                    _SuccessToastBanner(
                                      message:
                                          'Medical record updated successfully!',
                                      onDismiss: () => setState(
                                          () => _showSuccessBanner = false),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (_showRemovedUndoBanner &&
                                      _lastRemovedAttachmentId != null) ...[
                                    _AttachmentRemovedToastBar(
                                      onUndo: () => _undoAttachmentRemoval(
                                          _lastRemovedAttachmentId!),
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (_showSaveFailureCard) ...[
                                    _SaveFailureBannerCard(
                                      message: _saveFailureMessage ??
                                          'Your changes could not be saved at this moment. Please try again.',
                                      onContinueEditing: () => setState(
                                          () => _showSaveFailureCard = false),
                                      onTryAgain: _executeSave,
                                    ),
                                    const SizedBox(height: 14),
                                  ],
                                  if (isLandscape)
                                    _buildLandscapeLayout(context, record)
                                  else
                                    _buildPortraitOrTabletLayout(
                                      context,
                                      record,
                                      twoColumnFields: isTablet,
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      _EditBottomActionBar(
                        hasChanges: _hasChanges,
                        isOffline: isOffline,
                        isSaving: _saving,
                        canSave: _canSave && !isOffline,
                        onCancel: _handleCancelOrBack,
                        onSave: _handleSavePressed,
                      ),
                    ],
                  ),
                ),
                if (_saveStage == _SaveOverlayStage.uploadingFiles ||
                    _saveStage == _SaveOverlayStage.finalizing)
                  _SavingProgressModalOverlay(
                    stage: _saveStage,
                    fileIndex: _uploadingFileIndex,
                    fileCount: _uploadingFileCount,
                    progress: _uploadProgress,
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildPortraitOrTabletLayout(
    BuildContext context,
    MedicalRecord record, {
    required bool twoColumnFields,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EditingSummaryCard(
          title: _titleController.text.trim().isEmpty
              ? record.title
              : _titleController.text.trim(),
          category: _selectedCategory,
          attachmentCount: _activeAttachmentCount,
          addedDate: record.recordedDate,
        ),
        const SizedBox(height: 20),
        _buildRecordInformationSection(twoColumnFields: twoColumnFields),
        const SizedBox(height: 20),
        _buildHealthcareProviderSection(twoColumnFields: twoColumnFields),
        const SizedBox(height: 20),
        _buildAdditionalNotesSection(),
        const SizedBox(height: 20),
        _buildTagsSection(),
        const SizedBox(height: 20),
        _buildAttachmentsSection(),
        const SizedBox(height: 18),
        _PrivacyNoticeCard(),
        const SizedBox(height: 14),
        _RecordTimestampsFooter(
          addedAt: record.recordedDate,
          updatedAt: _lastUpdatedTimestamp,
        ),
      ],
    );
  }

  Widget _buildLandscapeLayout(BuildContext context, MedicalRecord record) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _EditingSummaryCard(
                    title: _titleController.text.trim().isEmpty
                        ? record.title
                        : _titleController.text.trim(),
                    category: _selectedCategory,
                    attachmentCount: _activeAttachmentCount,
                    addedDate: record.recordedDate,
                  ),
                  const SizedBox(height: 18),
                  _buildRecordInformationSection(twoColumnFields: false),
                  const SizedBox(height: 18),
                  _buildAdditionalNotesSection(),
                  const SizedBox(height: 18),
                  _buildTagsSection(),
                ],
              ),
            ),
            const SizedBox(width: 22),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildHealthcareProviderSection(twoColumnFields: false),
                  const SizedBox(height: 18),
                  _buildAttachmentsSection(),
                  const SizedBox(height: 18),
                  _PrivacyNoticeCard(),
                  const SizedBox(height: 14),
                  _RecordTimestampsFooter(
                    addedAt: record.recordedDate,
                    updatedAt: _lastUpdatedTimestamp,
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildRecordInformationSection({required bool twoColumnFields}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final categoryVisual =
        recordCategoryVisual(_selectedCategory, isDark: isDark);

    final categoryField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(text: 'Record Category', requiredMark: true),
        const SizedBox(height: 8),
        _PickerButtonField(
          icon: categoryVisual.icon,
          label: _selectedCategory.label,
          onTap: _pickCategory,
        ),
      ],
    );

    final dateField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldLabel(text: 'Record Date', requiredMark: true),
        const SizedBox(height: 8),
        _PickerButtonField(
          icon: LucideIcons.calendar,
          label: DateFormatters.shortDate(_selectedDate),
          hasError: _dateError != null,
          onTap: _pickDate,
        ),
        const SizedBox(height: 6),
        Text(
          _dateError ?? 'The date shown on your medical document.',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: _dateError != null
                ? (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626))
                : muted,
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeader(
          title: 'Record Information',
          subtitle: 'Update the details of your medical document.',
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const Expanded(
              child: _FieldLabel(text: 'Record Title', requiredMark: true),
            ),
            Text(
              '${_titleController.text.length} / $_maxTitleLength',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _StyledInputContainer(
          hasError: _titleError != null,
          child: TextField(
            controller: _titleController,
            maxLength: _maxTitleLength,
            onChanged: _validateTitle,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: Icon(
                LucideIcons.fileText,
                size: 18,
                color: muted,
              ),
              hintText: 'Enter record title',
            ),
          ),
        ),
        if (_titleError != null) ...[
          const SizedBox(height: 6),
          Text(
            _titleError!,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (twoColumnFields)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: categoryField),
              const SizedBox(width: 14),
              Expanded(child: dateField),
            ],
          )
        else ...[
          categoryField,
          const SizedBox(height: 14),
          dateField,
        ],
      ],
    );
  }

  Widget _buildHealthcareProviderSection({required bool twoColumnFields}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final doctorField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel(text: 'Doctor Name'),
        const SizedBox(height: 8),
        _StyledInputContainer(
          child: TextField(
            controller: _providerController,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: Icon(
                LucideIcons.stethoscope,
                size: 18,
                color: muted,
              ),
              hintText: 'e.g., Dr. Arjun Mehta',
            ),
          ),
        ),
      ],
    );

    final facilityField = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _FieldLabel(text: 'Healthcare Facility'),
        const SizedBox(height: 8),
        _StyledInputContainer(
          child: TextField(
            controller: _facilityController,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 14,
              ),
              prefixIcon: Icon(
                LucideIcons.building2,
                size: 18,
                color: muted,
              ),
              hintText: 'e.g., Nova Diagnostics',
            ),
          ),
        ),
      ],
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(
          title: 'Healthcare Provider',
          subtitle: 'Add information about where this document was issued.',
        ),
        const SizedBox(height: 14),
        if (twoColumnFields)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: doctorField),
              const SizedBox(width: 14),
              Expanded(child: facilityField),
            ],
          )
        else ...[
          doctorField,
          const SizedBox(height: 14),
          facilityField,
        ],
      ],
    );
  }

  Widget _buildAdditionalNotesSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(title: 'Additional Notes'),
        const SizedBox(height: 10),
        Row(
          children: [
            const Expanded(child: _FieldLabel(text: 'Notes')),
            Text(
              '${_notesController.text.length} / 2,000',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: muted,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        _StyledInputContainer(
          child: TextField(
            controller: _notesController,
            maxLines: 4,
            minLines: 4,
            maxLength: _maxNotesLength,
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 13.5, height: 1.45),
            decoration: const InputDecoration(
              counterText: '',
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.all(14),
              hintText: 'Add personal notes about this record...',
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'These are your personal notes and do not change the original medical document.',
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: muted,
          ),
        ),
      ],
    );
  }

  Widget _buildTagsSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final atTagLimit = _tags.length >= _maxTags;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: _SectionHeader(
                title: 'Tags',
                subtitle: 'Add labels to find your documents more easily.',
              ),
            ),
            Text(
              '${_tags.length} / $_maxTags',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ],
        ),
        if (_tags.isNotEmpty) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _tags
                .map(
                  (tag) => _TagChip(
                    label: tag,
                    onRemove: () => _removeTag(tag),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _StyledInputContainer(
                hasError: _tagError != null || atTagLimit,
                child: TextField(
                  controller: _tagController,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) {
                    if (_tagError != null) {
                      setState(() => _tagError = null);
                    }
                  },
                  onSubmitted: (_) => _addTag(),
                  style: const TextStyle(fontSize: 14),
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    hintText: 'Add a tag',
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(
              height: 48,
              child: FilledButton(
                onPressed: atTagLimit ? null : _addTag,
                style: FilledButton.styleFrom(
                  backgroundColor: isDark
                      ? AppColors.secondary
                      : AppColors.primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: isDark
                      ? const Color(0xFF1F3837)
                      : const Color(0xFF9AC9C3),
                  disabledForegroundColor: Colors.white70,
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Add',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
        if (_tagError != null || atTagLimit) ...[
          const SizedBox(height: 6),
          Text(
            _tagError ?? 'Maximum of 10 tags reached.',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildAttachmentsSection() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final atMaxAttachments = _activeAttachmentCount >= _maxAttachments;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Expanded(
              child: _SectionHeader(
                title: 'Attachments',
                subtitle: 'Manage the files associated with this medical record.',
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$_activeAttachmentCount of $_maxAttachments attachments',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: muted,
              ),
            ),
          ],
        ),
        if (_isMinimumAttachmentViolated) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF33181D) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'At least one document is required',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFB91C1C),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Keep at least one document on this record before saving, or restore a marked file.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.35,
                    color: isDark
                        ? const Color(0xFFFEE2E2)
                        : const Color(0xFFDC2626),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 12),
        ...List.generate(_attachments.length, (index) {
          final item = _attachments[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _AttachmentItemCard(
              item: item,
              onPreview: () => _previewAttachment(item),
              onMore: () => _openAttachmentOptions(index),
              onUndoRemoval: () => _undoAttachmentRemoval(item.draft.id),
              onDismissError: () {
                setState(() {
                  _attachments.removeWhere((e) => e.draft.id == item.draft.id);
                });
              },
            ),
          );
        }),
        const SizedBox(height: 2),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: OutlinedButton.icon(
            onPressed: atMaxAttachments ? null : _openAddFilesSheet,
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryColor,
              disabledForegroundColor: muted.withValues(alpha: 0.6),
              backgroundColor:
                  isDark ? AppColors.darkSurface : Colors.white,
              side: BorderSide(
                color: atMaxAttachments
                    ? (isDark ? AppColors.darkBorder : AppColors.border)
                    : primaryColor.withValues(alpha: 0.45),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: Icon(
              Icons.add_rounded,
              size: 18,
              color: atMaxAttachments
                  ? muted.withValues(alpha: 0.6)
                  : primaryColor,
            ),
            label: Text(
              atMaxAttachments
                  ? 'Maximum 5 attachments reached'
                  : 'Add Files',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _EditHeader extends StatelessWidget {
  const _EditHeader({required this.onBack, required this.onClose});

  final VoidCallback onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: Row(
        children: [
          _HeaderCircleButton(
            icon: Icons.arrow_back_rounded,
            surface: surface,
            border: border,
            color: textPrimary,
            onTap: onBack,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              children: [
                Text(
                  'Edit Medical Record',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Keep your health information up to date',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          _HeaderCircleButton(
            icon: Icons.close_rounded,
            surface: surface,
            border: border,
            color: textPrimary,
            onTap: onClose,
          ),
        ],
      ),
    );
  }
}

class _HeaderCircleButton extends StatelessWidget {
  const _HeaderCircleButton({
    required this.icon,
    required this.surface,
    required this.border,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color surface;
  final Color border;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: surface,
          shape: BoxShape.circle,
          border: Border.all(color: border),
        ),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}

class _EditingSummaryCard extends StatelessWidget {
  const _EditingSummaryCard({
    required this.title,
    required this.category,
    required this.attachmentCount,
    required this.addedDate,
  });

  final String title;
  final RecordCategory category;
  final int attachmentCount;
  final DateTime addedDate;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg =
        isDark ? const Color(0xFF0D3530) : const Color(0xFFD3F3ED);
    final cardBorder =
        isDark ? const Color(0xFF1A5A52) : const Color(0xFFB5E9DF);
    final accent = isDark ? AppColors.secondary : AppColors.primary;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final subColor = isDark ? const Color(0xFFB7DDD7) : const Color(0xFF285751);
    final visual = recordCategoryVisual(category, isDark: isDark);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.pencil, size: 13, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Editing existing record',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  'Added on ${DateFormatters.shortDate(addedDate)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: subColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(visual.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${category.label} • $attachmentCount '
                      '${attachmentCount == 1 ? 'attachment' : 'attachments'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: subColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.text, this.requiredMark = false});

  final String text;
  final bool requiredMark;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;

    return RichText(
      text: TextSpan(
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: FontWeight.w700,
          color: textPrimary,
        ),
        children: [
          TextSpan(text: text),
          if (requiredMark)
            const TextSpan(
              text: ' *',
              style: TextStyle(color: Color(0xFFEF4444)),
            ),
        ],
      ),
    );
  }
}

class _StyledInputContainer extends StatelessWidget {
  const _StyledInputContainer({required this.child, this.hasError = false});

  final Widget child;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = hasError
        ? const Color(0xFFEF4444)
        : (isDark ? AppColors.darkBorder : AppColors.border);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor, width: hasError ? 1.4 : 1),
      ),
      child: child,
    );
  }
}

class _PickerButtonField extends StatelessWidget {
  const _PickerButtonField({
    required this.icon,
    required this.label,
    required this.onTap,
    this.hasError = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool hasError;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: _StyledInputContainer(
        hasError: hasError,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, size: 18, color: muted),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
              ),
              Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _TagChip extends StatelessWidget {
  const _TagChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? const Color(0xFF0E3832) : const Color(0xFFD5F5EE);
    final fg = isDark ? const Color(0xFF6EE7D8) : const Color(0xFF0B6D62);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: onRemove,
            borderRadius: BorderRadius.circular(10),
            child: Icon(Icons.close_rounded, size: 14, color: fg),
          ),
        ],
      ),
    );
  }
}

class _AttachmentItemCard extends StatelessWidget {
  const _AttachmentItemCard({
    required this.item,
    required this.onPreview,
    required this.onMore,
    required this.onUndoRemoval,
    required this.onDismissError,
  });

  final _EditAttachmentItem item;
  final VoidCallback onPreview;
  final VoidCallback onMore;
  final VoidCallback onUndoRemoval;
  final VoidCallback onDismissError;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final borderColor = item.hasError
        ? const Color(0xFFEF4444)
        : (isDark ? AppColors.darkBorder : AppColors.border);
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    final file = item.draft;
    final isPdf = file.isPdf;
    final iconBoxBg = item.hasError
        ? (isDark ? const Color(0xFF3E1920) : const Color(0xFFFEE2E2))
        : (isPdf
            ? (isDark ? const Color(0xFF3B1A21) : const Color(0xFFFEE2E2))
            : (isDark ? const Color(0xFF103731) : const Color(0xFFCCFBF1)));
    final iconColor = item.hasError
        ? const Color(0xFFEF4444)
        : (isPdf
            ? const Color(0xFFE11D48)
            : (isDark ? AppColors.secondary : AppColors.primary));

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: item.hasError ? 1.3 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBoxBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  item.hasError
                      ? LucideIcons.triangleAlert
                      : (isPdf ? LucideIcons.fileText : LucideIcons.image),
                  size: 20,
                  color: iconColor,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Opacity(
                  opacity: item.isPendingRemoval ? 0.55 : 1.0,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          decoration: item.isPendingRemoval
                              ? TextDecoration.lineThrough
                              : null,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${file.extensionLabel} • ${file.sizeLabel}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                          color: muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      _AttachmentStatusBadge(
                        badgeState: item.badgeState,
                        hasError: item.hasError,
                        errorIsDuplicate:
                            file.state == UploadFileState.duplicate,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 6),
              if (item.hasError)
                IconButton(
                  onPressed: onDismissError,
                  icon: Icon(
                    LucideIcons.trash2,
                    size: 18,
                    color: muted,
                  ),
                  tooltip: 'Dismiss',
                )
              else if (item.isPendingRemoval)
                TextButton(
                  onPressed: onUndoRemoval,
                  style: TextButton.styleFrom(
                    foregroundColor:
                        isDark ? AppColors.secondary : AppColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: const Text(
                    'Undo',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                )
              else ...[
                IconButton(
                  onPressed: onPreview,
                  icon: Icon(LucideIcons.eye, size: 19, color: muted),
                  tooltip: 'Preview Document',
                ),
                IconButton(
                  onPressed: onMore,
                  icon: Icon(Icons.more_vert_rounded, size: 20, color: muted),
                  tooltip: 'Attachment Options',
                ),
              ],
            ],
          ),
          if (item.hasError) ...[
            const SizedBox(height: 8),
            Text(
              item.errorBanner!,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? const Color(0xFFFCA5A5)
                    : const Color(0xFFDC2626),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AttachmentStatusBadge extends StatelessWidget {
  const _AttachmentStatusBadge({
    required this.badgeState,
    required this.hasError,
    required this.errorIsDuplicate,
  });

  final _AttachmentBadgeState badgeState;
  final bool hasError;
  final bool errorIsDuplicate;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (hasError && errorIsDuplicate) {
      return _pill(
        label: 'Duplicate',
        bg: isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
        fg: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
      );
    }

    return switch (badgeState) {
      _AttachmentBadgeState.existing => _pill(
          label: 'Existing File',
          bg: isDark ? const Color(0xFF1F2F3C) : const Color(0xFFF1F5F9),
          fg: isDark ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
        ),
      _AttachmentBadgeState.readyToUpload => _pill(
          label: 'Ready to Upload',
          bg: isDark ? const Color(0xFF0E3832) : const Color(0xFFD1FAE5),
          fg: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF047857),
        ),
      _AttachmentBadgeState.pendingRemoval => _pill(
          label: 'Pending Removal',
          bg: isDark ? const Color(0xFF421C22) : const Color(0xFFFEE2E2),
          fg: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFDC2626),
        ),
    };
  }

  Widget _pill({required String label, required Color bg, required Color fg}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }
}

class _PrivacyNoticeCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final textSecondary =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F3530) : const Color(0xFFDDF5F0),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.shieldCheck, size: 17, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your documents stay private',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Changes to this record are stored in your personal Healora account. Your documents are not automatically shared with doctors or other users.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RecordTimestampsFooter extends StatelessWidget {
  const _RecordTimestampsFooter({
    required this.addedAt,
    required this.updatedAt,
  });

  final DateTime addedAt;
  final DateTime updatedAt;

  String _formatStamp(DateTime dt) {
    final hour = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '${DateFormatters.shortDate(dt)}, $hour:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Column(
      children: [
        Text(
          'Originally added: ${_formatStamp(addedAt)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: muted,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          'Last updated: ${_formatStamp(updatedAt)}',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: muted,
          ),
        ),
      ],
    );
  }
}

class _EditBottomActionBar extends StatelessWidget {
  const _EditBottomActionBar({
    required this.hasChanges,
    required this.isOffline,
    required this.isSaving,
    required this.canSave,
    required this.onCancel,
    required this.onSave,
  });

  final bool hasChanges;
  final bool isOffline;
  final bool isSaving;
  final bool canSave;
  final VoidCallback onCancel;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: BoxDecoration(
        color: surface,
        border: Border(top: BorderSide(color: border)),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (isOffline)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    "You're offline. Changes cannot be saved right now.",
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark
                          ? const Color(0xFFFBBF24)
                          : const Color(0xFFB45309),
                    ),
                  ),
                )
              else if (hasChanges)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'You have unsaved changes.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: accent,
                    ),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: isSaving ? null : onCancel,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: textPrimary,
                          side: BorderSide(color: border),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'Cancel',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 48,
                      child: FilledButton(
                        key: const Key('editRecordSaveChangesButton'),
                        onPressed: canSave ? onSave : null,
                        style: FilledButton.styleFrom(
                          backgroundColor: accent,
                          foregroundColor: Colors.white,
                          disabledBackgroundColor: isDark
                              ? const Color(0xFF1F3837)
                              : const Color(0xFF9AC9C3),
                          disabledForegroundColor: Colors.white70,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        child: isSaving
                            ? const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  ),
                                  SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      'Saving changes...',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Save Changes',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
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
}

class _SuccessToastBanner extends StatelessWidget {
  const _SuccessToastBanner({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1D2B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Icon(
            LucideIcons.circleCheck,
            size: 18,
            color: AppColors.secondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          InkWell(
            onTap: onDismiss,
            child: const Icon(Icons.close_rounded, size: 16, color: Colors.white70),
          ),
        ],
      ),
    );
  }
}

class _AttachmentRemovedToastBar extends StatelessWidget {
  const _AttachmentRemovedToastBar({required this.onUndo});

  final VoidCallback onUndo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0E1D2B),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Attachment removed',
              style: TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onUndo,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.secondary,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              minimumSize: const Size(0, 30),
            ),
            child: const Text(
              'Undo',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
            ),
          ),
        ],
      ),
    );
  }
}

class _SaveFailureBannerCard extends StatelessWidget {
  const _SaveFailureBannerCard({
    required this.message,
    required this.onContinueEditing,
    required this.onTryAgain,
  });

  final String message;
  final VoidCallback onContinueEditing;
  final VoidCallback onTryAgain;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF34181E) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                LucideIcons.triangleAlert,
                size: 18,
                color: Color(0xFFDC2626),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  "Couldn't save changes",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isDark
                        ? const Color(0xFFFCA5A5)
                        : const Color(0xFFB91C1C),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            message,
            style: TextStyle(
              fontSize: 12.5,
              height: 1.35,
              color: isDark ? const Color(0xFFFEE2E2) : const Color(0xFFDC2626),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onContinueEditing,
                  style: OutlinedButton.styleFrom(
                    foregroundColor:
                        isDark ? Colors.white : AppColors.textPrimary,
                    backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                    side: BorderSide(
                      color: isDark ? AppColors.darkBorder : AppColors.border,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Continue Editing',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onTryAgain,
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Try Again',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SavingProgressModalOverlay extends StatelessWidget {
  const _SavingProgressModalOverlay({
    required this.stage,
    required this.fileIndex,
    required this.fileCount,
    required this.progress,
  });

  final _SaveOverlayStage stage;
  final int fileIndex;
  final int fileCount;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    final isUploading = stage == _SaveOverlayStage.uploadingFiles;
    final pct = (progress * 100).round();

    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.45),
      child: Center(
        child: Container(
          width: 300,
          margin: const EdgeInsets.symmetric(horizontal: 24),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3832)
                      : const Color(0xFFD5F5EE),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isUploading
                      ? LucideIcons.cloudUpload
                      : LucideIcons.circleCheck,
                  color: accent,
                  size: 22,
                ),
              ),
              const SizedBox(height: 14),
              Text(
                isUploading
                    ? 'Uploading $fileIndex of $fileCount files'
                    : 'Finalizing changes...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w800,
                  color: textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                isUploading
                    ? '$pct% Uploaded'
                    : 'Updating your medical record securely...',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: muted,
                ),
              ),
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: isUploading ? progress : 0.9,
                  minHeight: 6,
                  backgroundColor:
                      isDark ? AppColors.darkBorder : const Color(0xFFE2E8F0),
                  color: accent,
                ),
              ),
              if (isUploading) ...[
                const SizedBox(height: 10),
                Text(
                  'Stay on this page so your new attachments finish uploading safely.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: muted,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EditRecordSkeleton extends StatelessWidget {
  const _EditRecordSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final blockColor =
        isDark ? AppColors.darkSurface : const Color(0xFFE6ECF2);

    Widget box(double h) => Container(
          height: h,
          decoration: BoxDecoration(
            color: blockColor,
            borderRadius: BorderRadius.circular(16),
          ),
        );

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: Column(
        children: [
          box(96),
          const SizedBox(height: 16),
          box(54),
          const SizedBox(height: 12),
          box(54),
          const SizedBox(height: 12),
          box(54),
          const SizedBox(height: 18),
          box(110),
          const SizedBox(height: 18),
          box(84),
        ],
      ),
    );
  }
}

class _EditTerminalStateCard extends StatelessWidget {
  const _EditTerminalStateCard({
    required this.icon,
    required this.iconTint,
    required this.iconColor,
    required this.title,
    required this.message,
    required this.ctaLabel,
    required this.onPressed,
  });

  final IconData icon;
  final Color iconTint;
  final Color iconColor;
  final String title;
  final String message;
  final String ctaLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : Colors.white;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final accent = isDark ? AppColors.secondary : AppColors.primary;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: iconTint,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: iconColor, size: 22),
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: muted,
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: FilledButton(
                    onPressed: onPressed,
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(
                      ctaLabel,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<RecordCategory?> _showChangeRecordCategorySheet(
  BuildContext context, {
  required RecordCategory current,
}) {
  var query = '';
  return showModalBottomSheet<RecordCategory>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final accent = isDark ? AppColors.secondary : AppColors.primary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final textPrimary =
            isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
        final muted =
            isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

        final q = query.trim().toLowerCase();
        final filtered = browseDocumentCategories.where((cat) {
          if (q.isEmpty) return true;
          final visual = recordCategoryVisual(cat, isDark: isDark);
          return cat.label.toLowerCase().contains(q) ||
              visual.description.toLowerCase().contains(q);
        }).toList();

        return ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.78,
          ),
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              18,
              4,
              18,
              MediaQuery.viewInsetsOf(ctx).bottom + 18,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Change Record Category',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose the category that best describes this document.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 14),
                TextField(
                  onChanged: (v) => setModalState(() => query = v),
                  decoration: InputDecoration(
                    hintText: 'Search categories',
                    prefixIcon: Icon(LucideIcons.search, size: 17, color: muted),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            onPressed: () => setModalState(() => query = ''),
                            icon: Icon(Icons.close_rounded, size: 16, color: muted),
                          )
                        : null,
                    filled: true,
                    fillColor: isDark
                        ? AppColors.darkBackground
                        : const Color(0xFFF8FAFC),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(color: border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, index) {
                      final cat = filtered[index];
                      final isSelected = cat == current;
                      final visual = recordCategoryVisual(cat, isDark: isDark);
                      return InkWell(
                        onTap: () => Navigator.of(ctx).pop(cat),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? (isDark
                                    ? const Color(0xFF0E3832)
                                    : const Color(0xFFD5F5EE))
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isSelected ? accent : border,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                visual.icon,
                                size: 18,
                                color: isSelected ? accent : muted,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cat.label,
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                        color: textPrimary,
                                      ),
                                    ),
                                    Text(
                                      visual.description,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(
                                  LucideIcons.circleCheck,
                                  size: 18,
                                  color: accent,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 46,
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Cancel',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

enum _AttachmentOptionAction { preview, moveUp, moveDown, remove }

Future<_AttachmentOptionAction?> _showAttachmentOptionsSheet(
  BuildContext context, {
  required UploadDraftFile file,
  required bool canMoveUp,
  required bool canMoveDown,
}) {
  return showModalBottomSheet<_AttachmentOptionAction>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    backgroundColor: Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurface
        : Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;

      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Attachment Options',
              style: TextStyle(
                fontSize: 16.5,
                fontWeight: FontWeight.w800,
                color: textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${file.name} • ${file.extensionLabel} • ${file.sizeLabel}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
            const SizedBox(height: 14),
            ListTile(
              leading: Icon(LucideIcons.eye, size: 18, color: textPrimary),
              title: Text(
                'Preview Document',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap: () => Navigator.of(ctx).pop(_AttachmentOptionAction.preview),
            ),
            if (canMoveUp)
              ListTile(
                leading: Icon(Icons.arrow_upward_rounded, size: 18, color: textPrimary),
                title: Text(
                  'Move Up',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onTap: () =>
                    Navigator.of(ctx).pop(_AttachmentOptionAction.moveUp),
              ),
            if (canMoveDown)
              ListTile(
                leading: Icon(
                  Icons.arrow_downward_rounded,
                  size: 18,
                  color: textPrimary,
                ),
                title: Text(
                  'Move Down',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                onTap: () =>
                    Navigator.of(ctx).pop(_AttachmentOptionAction.moveDown),
              ),
            ListTile(
              leading: const Icon(
                LucideIcons.trash2,
                size: 18,
                color: Color(0xFFDC2626),
              ),
              title: const Text(
                'Remove Attachment',
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFDC2626),
                ),
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap: () =>
                  Navigator.of(ctx).pop(_AttachmentOptionAction.remove),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              child: OutlinedButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: textPrimary,
                  side: BorderSide(color: border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<bool> _showRemoveAttachmentDialog(
  BuildContext context, {
  required UploadDraftFile file,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Remove this attachment?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'This file will be removed from the medical record when you save your changes.',
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkBackground
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    file.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${file.extensionLabel} • ${file.sizeLabel}',
                    style: TextStyle(fontSize: 11.5, color: muted),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Keep Attachment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Remove Attachment',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

Future<bool> _showConfirmSaveChangesDialog(
  BuildContext context, {
  required String recordTitle,
  required int addedCount,
  required int removedCount,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;
      final accent = isDark ? AppColors.secondary : AppColors.primary;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Save record changes?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Review attachment changes before updating this record. These changes take effect immediately.',
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkBackground
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: border),
              ),
              child: Column(
                children: [
                  _SummaryKeyValueRow(label: 'Record', value: recordTitle),
                  const SizedBox(height: 6),
                  _SummaryKeyValueRow(
                    label: 'New Attachments',
                    value: addedCount == 0
                        ? '0 files'
                        : '+$addedCount ${addedCount == 1 ? 'file' : 'files'}',
                    valueColor: addedCount > 0 ? accent : muted,
                  ),
                  const SizedBox(height: 6),
                  _SummaryKeyValueRow(
                    label: 'Attachments Removed',
                    value: removedCount == 0
                        ? '0 files'
                        : '-$removedCount ${removedCount == 1 ? 'file' : 'files'}',
                    valueColor: removedCount > 0
                        ? const Color(0xFFDC2626)
                        : muted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Continue Editing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Save Changes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

class _SummaryKeyValueRow extends StatelessWidget {
  const _SummaryKeyValueRow({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary =
        isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
    final muted = isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;

    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(fontSize: 12, color: muted),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: valueColor ?? textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

Future<bool> _showDiscardChangesDialog(BuildContext context) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Discard unsaved changes?',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Changes you made to this medical record will not be saved.',
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: textPrimary,
                      side: BorderSide(color: border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Continue Editing',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(ctx).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: const Text(
                      'Discard Changes',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    },
  );
  return result ?? false;
}

enum _ConcurrentChoice { reviewLatest, keepEditing, discardMine }

Future<_ConcurrentChoice?> _showConcurrentModificationDialog(
  BuildContext context,
) {
  return showDialog<_ConcurrentChoice>(
    context: context,
    builder: (ctx) {
      final isDark = Theme.of(ctx).brightness == Brightness.dark;
      final surface = isDark ? AppColors.darkSurface : Colors.white;
      final textPrimary =
          isDark ? AppColors.darkTextPrimary : AppColors.textPrimary;
      final muted =
          isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
      final border = isDark ? AppColors.darkBorder : AppColors.border;
      final accent = isDark ? AppColors.secondary : AppColors.primary;

      return AlertDialog(
        backgroundColor: surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'This record has changed',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: textPrimary,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'A newer version of this record is available. Review the latest information before saving your changes.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: muted, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(_ConcurrentChoice.reviewLatest),
              style: FilledButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Review Latest Version',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(_ConcurrentChoice.keepEditing),
              style: OutlinedButton.styleFrom(
                foregroundColor: textPrimary,
                side: BorderSide(color: border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Keep Editing',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () =>
                  Navigator.of(ctx).pop(_ConcurrentChoice.discardMine),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFDC2626),
                side: BorderSide(color: border),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Discard My Changes',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );
    },
  );
}
