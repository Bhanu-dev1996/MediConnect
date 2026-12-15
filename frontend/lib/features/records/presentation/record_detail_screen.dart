import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/errors/app_exception.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/status_badge.dart';
import 'package:mediconnect/domain/models/medical_record.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';
import 'package:mediconnect/features/records/controllers/records_controller.dart';
import 'package:mediconnect/features/records/presentation/preview_documents_helpers.dart';
import 'package:mediconnect/features/records/presentation/record_detail_sheets.dart';
import 'package:mediconnect/features/records/presentation/record_upload_helpers.dart';
import 'package:mediconnect/features/records/presentation/records_sheets.dart';
import 'package:mediconnect/features/records/presentation/records_style.dart';
import 'package:mediconnect/features/records/presentation/share_download_sheet_and_modals.dart';

class RecordDetailScreen extends ConsumerStatefulWidget {
  const RecordDetailScreen({
    super.key,
    required this.recordId,
  });

  final String recordId;

  @override
  ConsumerState<RecordDetailScreen> createState() => _RecordDetailScreenState();
}

class _RecordDetailScreenState extends ConsumerState<RecordDetailScreen> {
  bool _notesExpanded = false;
  final Set<String> _failedDocIds = {};

  List<UploadDraftFile> _deriveDocuments(MedicalRecord record) {
    if (record.attachments.isNotEmpty) {
      return [
        for (final att in record.attachments)
          UploadDraftFile(
            id: att.id,
            name: att.originalFilename,
            extensionLabel: att.extensionLabel,
            sizeMb: att.sizeMb.clamp(0.05, 50.0),
            pageCount: att.isPdf ? 3 : 1,
          ),
      ];
    }

    final raw = (record.attachmentLabel ?? '').trim();
    if (raw.isEmpty) {
      final safeBase = record.title
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_|_$'), '');
      final isImgCat = record.category == RecordCategory.imaging;
      return [
        UploadDraftFile(
          id: '${record.id}-doc-1',
          name: '${safeBase.isEmpty ? 'medical_record' : safeBase}.${isImgCat ? 'jpg' : 'pdf'}',
          extensionLabel: isImgCat ? 'JPG' : 'PDF',
          sizeMb: isImgCat ? 1.4 : 2.2,
          pageCount: isImgCat ? 1 : 3,
        ),
      ];
    }

    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    return [
      for (var i = 0; i < parts.length; i++)
        UploadDraftFile(
          id: '${record.id}-doc-${i + 1}',
          name: parts[i],
          extensionLabel: parts[i].contains('.')
              ? parts[i].split('.').last.toUpperCase()
              : 'PDF',
          sizeMb: parts[i].toUpperCase().endsWith('.PDF') ? 2.4 : 1.4,
          pageCount: parts[i].toUpperCase().endsWith('.PDF') ? 3 : 1,
        ),
    ];
  }

  ({String notes, List<String> tags}) _parseSummaryAndTags(
    MedicalRecord record,
  ) {
    var text = record.summary.trim();
    final tagMatch = RegExp(r'•\s*Tags:\s*(.+)$').firstMatch(text);
    final extractedTags = <String>[];
    if (tagMatch != null) {
      extractedTags.addAll(
        tagMatch
            .group(1)!
            .split(',')
            .map((t) => t.trim())
            .where((t) => t.isNotEmpty),
      );
      text = text.substring(0, tagMatch.start).trim();
    }
    text = text.replaceFirst(RegExp(r'^\[[^\]]+\]\s*'), '').trim();
    if (text.startsWith('Uploaded ')) {
      text = '';
    }
    if (extractedTags.isEmpty) {
      extractedTags.add(record.category.label);
    }
    return (notes: text, tags: extractedTags);
  }

  String _formatLongDate(DateTime dt) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _handleOpenSingleDoc(
    MedicalRecord record,
    UploadDraftFile doc,
    bool isOffline,
  ) async {
    if (isOffline) {
      setState(() => _failedDocIds.add(doc.id));
      return;
    }
    setState(() => _failedDocIds.remove(doc.id));
    await context.push(
      '/records/${record.id}/viewer?attachmentId=${Uri.encodeComponent(doc.id)}',
    );
  }

  Future<void> _handleViewFlow(
    MedicalRecord record,
    List<UploadDraftFile> docs,
    bool isOffline,
  ) async {
    if (docs.length <= 1) {
      if (isOffline && docs.isNotEmpty) {
        setState(() => _failedDocIds.add(docs.first.id));
        return;
      }
      final suffix = docs.isNotEmpty
          ? '?attachmentId=${Uri.encodeComponent(docs.first.id)}'
          : '';
      await context.push('/records/${record.id}/viewer$suffix');
      return;
    }
    final selected = await showSelectDocumentSheet(context, documents: docs);
    if (selected == null || !mounted) return;
    await _handleOpenSingleDoc(record, selected, isOffline);
  }

  Future<void> _handleDownloadFlow(
    MedicalRecord record,
    List<UploadDraftFile> docs, {
    String? docName,
  }) async {
    final docQuery = docName != null && docName.isNotEmpty
        ? '&doc=${Uri.encodeComponent(docName)}'
        : '';
    await context.push(
      '/records/${record.id}/share-download?mode=download$docQuery',
    );
  }

  Future<void> _handleShareFlow(
    MedicalRecord record,
    List<UploadDraftFile> docs, {
    String? docName,
  }) async {
    if (docName != null && docName.isNotEmpty) {
      await context.push(
        '/records/${record.id}/share-download?mode=share&doc=${Uri.encodeComponent(docName)}',
      );
      return;
    }
    final chosenMode = await showShareOrDownloadModeSheet(
      context,
      recordTitle: record.title,
      attachmentCount: docs.isEmpty ? 1 : docs.length,
    );
    if (!mounted || chosenMode == null) return;
    await context.push(
      '/records/${record.id}/share-download?mode=${chosenMode.name}',
    );
  }

  Future<void> _handleDeleteFlow(MedicalRecord record) async {
    final deleted = await showDeleteRecordSheet(context, ref, record);
    if (deleted && mounted) {
      context.go('/records');
    }
  }

  Future<void> _openDocumentMenu(
    MedicalRecord record,
    UploadDraftFile doc,
    bool isOffline,
  ) async {
    final action = await showDocumentOptionsSheet(context, file: doc);
    if (!mounted || action == null) return;
    switch (action) {
      case 'open':
        await _handleOpenSingleDoc(record, doc, isOffline);
      case 'download':
        await _handleDownloadFlow(record, [doc], docName: doc.name);
      case 'share':
        await _handleShareFlow(record, [doc], docName: doc.name);
    }
  }

  Future<void> _openRecordMenu(
    MedicalRecord record,
    List<UploadDraftFile> docs,
    bool isOffline,
  ) async {
    final action = await showRecordOptionsSheet(
      context,
      record: record,
      docCount: docs.length,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case 'edit':
        context.push('/records/${record.id}/edit');
      case 'view':
        await _handleViewFlow(record, docs, isOffline);
      case 'download':
        await _handleDownloadFlow(record, docs);
      case 'share':
        await _handleShareFlow(record, docs);
      case 'delete':
        await _handleDeleteFlow(record);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;
    final isOffline = ref.watch(dashboardOfflineProvider);

    final recordAsync = ref.watch(recordDetailProvider(widget.recordId));

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTablet = constraints.maxWidth >= 768;
            final hPad = isTablet ? 28.0 : 20.0;

            return recordAsync.when(
              loading: () => _buildLoadingSkeleton(
                hPad: hPad,
                isDark: isDark,
                primaryColor: primaryColor,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                textTheme: textTheme,
              ),
              error: (err, _) => _buildErrorView(
                error: err,
                hPad: hPad,
                isDark: isDark,
                primaryColor: primaryColor,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                subtleText: subtleText,
                textTheme: textTheme,
              ),
              data: (record) {
                if (record == null) {
                  return _buildUnavailableView(
                    hPad: hPad,
                    isDark: isDark,
                    primaryColor: primaryColor,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    subtleText: subtleText,
                    textTheme: textTheme,
                  );
                }

                final docs = _deriveDocuments(record);
                final parsed = _parseSummaryAndTags(record);
                final totalMb =
                    docs.fold<double>(0.0, (s, d) => s + d.sizeMb);
                final formatsLabel = docs
                    .map((d) => d.extensionLabel.toUpperCase())
                    .toSet()
                    .join(', ');
                final catVisual = recordCategoryVisual(
                  record.category,
                  isDark: isDark,
                );
                final hasProvider =
                    record.providerName.trim().isNotEmpty &&
                        record.providerName.trim() != 'Self Uploaded';
                final hasFacility =
                    record.facilityName.trim().isNotEmpty &&
                        record.facilityName.trim() != 'Patient Uploaded';
                final uploadedStamp =
                    '${DateFormatters.shortDate(record.recordedDate)}, 2:06 PM';

                final heroCard = Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFDDF7F0),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF10242D)
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    catVisual.icon,
                                    size: 13,
                                    color: primaryColor,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    record.category.label.toUpperCase(),
                                    style: TextStyle(
                                      color: primaryColor,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              record.title,
                              style: textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              _formatLongDate(record.recordedDate),
                              style: textTheme.bodySmall?.copyWith(
                                color: isDark
                                    ? const Color(0xFFCCFBF1)
                                    : const Color(0xFF115E59),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${docs.length} document${docs.length == 1 ? '' : 's'} · ${totalMb.toStringAsFixed(1)} MB',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                color: isDark
                                    ? const Color(0xFF99F6E4)
                                        .withValues(alpha: 0.85)
                                    : const Color(0xFF0F766E),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF132431)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(13),
                        ),
                        child: Icon(
                          LucideIcons.folderPlus,
                          color: primaryColor,
                          size: 21,
                        ),
                      ),
                    ],
                  ),
                );

                final quickActionsRow = Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _QuickActionCircle(
                      icon: LucideIcons.eye,
                      label: 'View',
                      isDark: isDark,
                      primaryColor: primaryColor,
                      onTap: () => _handleViewFlow(record, docs, isOffline),
                    ),
                    _QuickActionCircle(
                      icon: LucideIcons.download,
                      label: 'Download',
                      isDark: isDark,
                      primaryColor: primaryColor,
                      onTap: () => _handleDownloadFlow(record, docs),
                    ),
                    _QuickActionCircle(
                      key: const Key('shareRecordButton'),
                      icon: LucideIcons.share2,
                      label: 'Share',
                      isDark: isDark,
                      primaryColor: primaryColor,
                      onTap: () => _handleShareFlow(record, docs),
                    ),
                    _QuickActionCircle(
                      icon: LucideIcons.pencil,
                      label: 'Edit',
                      isDark: isDark,
                      primaryColor: primaryColor,
                      onTap: () => context.push('/records/${record.id}/edit'),
                    ),
                  ],
                );

                final recordInfoSection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Record Information',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          _InfoDetailRow(
                            icon: Icons.title_rounded,
                            label: 'Record Title',
                            value: record.title,
                            borderColor: borderColor,
                          ),
                          _InfoDetailRow(
                            icon: LucideIcons.fileText,
                            label: 'Category',
                            value: record.category.label,
                            borderColor: borderColor,
                          ),
                          _InfoDetailRow(
                            icon: LucideIcons.calendar,
                            label: 'Record Date',
                            value:
                                DateFormatters.shortDate(record.recordedDate),
                            borderColor: borderColor,
                          ),
                          _InfoDetailRow(
                            icon: Icons.attach_file_rounded,
                            label: 'Attachments',
                            value:
                                '${docs.length} document${docs.length == 1 ? '' : 's'}',
                            borderColor: borderColor,
                          ),
                          _InfoDetailRow(
                            icon: Icons.sd_storage_outlined,
                            label: 'Total Size',
                            value: '${totalMb.toStringAsFixed(1)} MB',
                            borderColor: borderColor,
                          ),
                          _InfoDetailRow(
                            icon: Icons.description_outlined,
                            label: 'File Formats',
                            value: formatsLabel,
                            borderColor: borderColor,
                            showDivider: false,
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final documentsSection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Documents',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${docs.length} file${docs.length == 1 ? '' : 's'}',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    for (final doc in docs)
                      Builder(
                        builder: (_) {
                          final docFailed = _failedDocIds.contains(doc.id);
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: docFailed
                                  ? (isDark
                                      ? const Color(0xFF35181C)
                                      : AppColors.errorBg)
                                  : surfaceColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: docFailed
                                    ? AppColors.error.withValues(alpha: 0.45)
                                    : borderColor,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 36,
                                      height: 36,
                                      decoration: BoxDecoration(
                                        color: doc.isPdf
                                            ? (isDark
                                                ? const Color(0xFF35181C)
                                                : AppColors.errorBg)
                                            : (isDark
                                                ? const Color(0xFF103132)
                                                : const Color(0xFFCCFBF1)),
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      child: Icon(
                                        doc.isPdf
                                            ? LucideIcons.fileText
                                            : LucideIcons.image,
                                        color: doc.isPdf
                                            ? AppColors.error
                                            : primaryColor,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            doc.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          Text(
                                            '${doc.extensionLabel} ${doc.isPdf ? 'document' : 'image'} · ${doc.sizeLabel}',
                                            style: textTheme.labelSmall
                                                ?.copyWith(
                                              color: subtleText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (docFailed)
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: primaryColor,
                                          foregroundColor: isDark
                                              ? AppColors.darkBackground
                                              : Colors.white,
                                          minimumSize: const Size(54, 30),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                        onPressed: () => _handleOpenSingleDoc(
                                          record,
                                          doc,
                                          isOffline,
                                        ),
                                        child: const Text(
                                          'Retry',
                                          style: TextStyle(fontSize: 11.5),
                                        ),
                                      )
                                    else ...[
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'View document',
                                        onPressed: () => _handleOpenSingleDoc(
                                          record,
                                          doc,
                                          isOffline,
                                        ),
                                        icon: Icon(
                                          LucideIcons.eye,
                                          size: 18,
                                          color: subtleText,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        tooltip: 'Document options',
                                        onPressed: () => _openDocumentMenu(
                                          record,
                                          doc,
                                          isOffline,
                                        ),
                                        icon: Icon(
                                          Icons.more_vert_rounded,
                                          size: 18,
                                          color: subtleText,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                if (docFailed) ...[
                                  const SizedBox(height: 6),
                                  const Text(
                                    'Unable to open this document right now. Other files remain available.',
                                    style: TextStyle(
                                      color: AppColors.error,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                );

                final providerSection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Healthcare Provider',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (!hasProvider && !hasFacility)
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  LucideIcons.userCheck,
                                  size: 17,
                                  color: subtleText,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'No provider information added',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'You can add the doctor or healthcare facility associated with this record.',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryColor,
                                side: BorderSide(
                                  color: primaryColor.withValues(alpha: 0.45),
                                ),
                                minimumSize: const Size(0, 34),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              onPressed: () =>
                                  context.push('/records/${record.id}/edit'),
                              child: const Text('Add Information'),
                            ),
                          ],
                        ),
                      )
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: surfaceColor,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          children: [
                            if (hasProvider)
                              _InfoDetailRow(
                                icon: LucideIcons.userCheck,
                                label: 'Treating Doctor',
                                value: record.providerName,
                                borderColor: borderColor,
                                showDivider: hasFacility,
                              ),
                            if (hasFacility)
                              _InfoDetailRow(
                                icon: LucideIcons.building2,
                                label: 'Hospital / Clinic / Laboratory',
                                value: record.facilityName,
                                borderColor: borderColor,
                                showDivider: false,
                              ),
                          ],
                        ),
                      ),
                  ],
                );

                final notesText = parsed.notes;
                final isLongNotes = notesText.length > 110;
                final notesSection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Notes',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: notesText.isEmpty
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'No notes added',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      context.push('/records/${record.id}/edit'),
                                  child: const Text('Add Notes'),
                                ),
                              ],
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notesText,
                                  maxLines:
                                      _notesExpanded || !isLongNotes ? null : 3,
                                  overflow: _notesExpanded || !isLongNotes
                                      ? null
                                      : TextOverflow.ellipsis,
                                  style: textTheme.bodySmall?.copyWith(
                                    height: 1.45,
                                    fontSize: 12.5,
                                  ),
                                ),
                                if (isLongNotes) ...[
                                  const SizedBox(height: 6),
                                  InkWell(
                                    onTap: () => setState(
                                      () => _notesExpanded = !_notesExpanded,
                                    ),
                                    child: Text(
                                      _notesExpanded
                                          ? 'Show less'
                                          : 'Read More',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: primaryColor,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                  ],
                );

                final findingsSection = record.findings.isEmpty
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Measured Findings',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: surfaceColor,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: borderColor),
                            ),
                            child: Column(
                              children: [
                                for (final finding in record.findings)
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 8),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                finding.label,
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              if (finding.referenceRange !=
                                                  null)
                                                Text(
                                                  'Ref: ${finding.referenceRange}',
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: subtleText,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        StatusBadge(
                                          label: finding.unit != null
                                              ? '${finding.value} ${finding.unit}'
                                              : finding.value,
                                          tone: finding.isAbnormal
                                              ? BadgeTone.warning
                                              : BadgeTone.success,
                                        ),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      );

                final tagsSection = parsed.tags.isEmpty
                    ? const SizedBox.shrink()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Tags',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final tag in parsed.tags)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0E3330)
                                        : const Color(0xFFE6FAF5),
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Text(
                                    tag,
                                    style: textTheme.labelSmall?.copyWith(
                                      color: primaryColor,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      );

                final activitySection = Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Record Activity',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Uploaded on',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                              Text(
                                uploadedStamp,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          Divider(height: 18, color: borderColor),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Last updated',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                              Text(
                                uploadedStamp,
                                style: textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );

                final privacyCard = Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark
                        ? const Color(0xFF0E3330)
                        : const Color(0xFFE6FAF5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: primaryColor.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        LucideIcons.shieldCheck,
                        size: 18,
                        color: primaryColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Private medical record',
                              style: textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: isDark
                                    ? const Color(0xFF99F6E4)
                                    : const Color(0xFF0F5149),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'This record is stored in your personal health locker. It is not automatically shared with doctors or other users.',
                              style: textTheme.bodySmall?.copyWith(
                                fontSize: 11.5,
                                height: 1.35,
                                color: isDark
                                    ? const Color(0xFFCCFBF1)
                                        .withValues(alpha: 0.85)
                                    : const Color(0xFF115E59),
                              ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => context.push('/profile/settings'),
                              child: Text(
                                'Privacy Settings',
                                style: textTheme.labelSmall?.copyWith(
                                  color: primaryColor,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );

                final offlineNotice = isOffline
                    ? Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF31240C)
                              : AppColors.warningBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(
                              Icons.wifi_off_rounded,
                              size: 17,
                              color: AppColors.warningText,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    "You're offline",
                                    style: textTheme.labelLarge?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFFFDE68A)
                                          : AppColors.warningText,
                                    ),
                                  ),
                                  Text(
                                    'Showing cached record details. Opening or sharing documents requires an internet connection.',
                                    style: textTheme.bodySmall?.copyWith(
                                      fontSize: 11.5,
                                      color: isDark
                                          ? const Color(0xFFFDE68A)
                                          : AppColors.warningText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox.shrink();

                final bottomButtons = isOffline
                    ? FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: primaryColor,
                          foregroundColor: isDark
                              ? AppColors.darkBackground
                              : Colors.white,
                        ),
                        onPressed: () => ref.invalidate(
                          recordDetailProvider(widget.recordId),
                        ),
                        icon: const Icon(Icons.refresh_rounded, size: 17),
                        label: const Text('Retry Connection'),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            key: const Key('openDocumentViewerButton'),
                            style: FilledButton.styleFrom(
                              backgroundColor: primaryColor,
                              foregroundColor: isDark
                                  ? AppColors.darkBackground
                                  : Colors.white,
                            ),
                            onPressed: () =>
                                _handleViewFlow(record, docs, isOffline),
                            icon: const Icon(LucideIcons.fileText, size: 17),
                            label: Text(
                              docs.length == 1
                                  ? 'View Document'
                                  : 'View Documents',
                            ),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: borderColor),
                            ),
                            onPressed: () => _handleShareFlow(record, docs),
                            icon: const Icon(LucideIcons.share2, size: 17),
                            label: const Text('Share Record'),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: TextButton.icon(
                              key: const Key('deleteRecordButton'),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.error,
                              ),
                              onPressed: () => _handleDeleteFlow(record),
                              icon: const Icon(LucideIcons.trash2, size: 15),
                              label: const Text('Delete Record'),
                            ),
                          ),
                        ],
                      );

                return Column(
                  children: [
                    _buildHeaderBar(
                      context,
                      hPad: hPad,
                      surfaceColor: surfaceColor,
                      borderColor: borderColor,
                      primaryColor: primaryColor,
                      textTheme: textTheme,
                      onEdit: () => context.push('/records/${record.id}/edit'),
                      onMore: () => _openRecordMenu(record, docs, isOffline),
                    ),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: isTablet ? 920 : 540,
                          ),
                          child: ListView(
                            padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 28),
                            children: [
                              offlineNotice,
                              heroCard,
                              const SizedBox(height: 14),
                              quickActionsRow,
                              const SizedBox(height: 18),
                              if (isTablet)
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      flex: 10,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          recordInfoSection,
                                          const SizedBox(height: 16),
                                          providerSection,
                                          const SizedBox(height: 16),
                                          activitySection,
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 22),
                                    Expanded(
                                      flex: 11,
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.stretch,
                                        children: [
                                          documentsSection,
                                          const SizedBox(height: 12),
                                          notesSection,
                                          if (record.findings.isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            findingsSection,
                                          ],
                                          if (parsed.tags.isNotEmpty) ...[
                                            const SizedBox(height: 16),
                                            tagsSection,
                                          ],
                                          const SizedBox(height: 16),
                                          privacyCard,
                                        ],
                                      ),
                                    ),
                                  ],
                                )
                              else ...[
                                recordInfoSection,
                                const SizedBox(height: 16),
                                documentsSection,
                                const SizedBox(height: 12),
                                providerSection,
                                const SizedBox(height: 16),
                                notesSection,
                                if (record.findings.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  findingsSection,
                                ],
                                if (parsed.tags.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  tagsSection,
                                ],
                                const SizedBox(height: 16),
                                activitySection,
                                const SizedBox(height: 16),
                                privacyCard,
                              ],
                              const SizedBox(height: 20),
                              bottomButtons,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeaderBar(
    BuildContext context, {
    required double hPad,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required TextTheme textTheme,
    VoidCallback? onEdit,
    VoidCallback? onMore,
  }) {
    return Padding(
      padding: EdgeInsets.fromLTRB(hPad, 10, hPad, 8),
      child: Row(
        children: [
          InkWell(
            onTap: () {
              if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              } else {
                context.go('/records');
              }
            },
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
              'Record Details',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          if (onEdit != null) ...[
            InkWell(
              key: const Key('editRecordNavButton'),
              onTap: onEdit,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: Icon(
                  LucideIcons.pencil,
                  size: 16,
                  color: primaryColor,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (onMore != null)
            InkWell(
              onTap: onMore,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                ),
                child: const Icon(Icons.more_vert_rounded, size: 18),
              ),
            )
          else if (onEdit == null)
            const SizedBox(width: 38),
        ],
      ),
    );
  }

  Widget _buildLoadingSkeleton({
    required double hPad,
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required TextTheme textTheme,
  }) {
    final shimmerColor =
        isDark ? const Color(0xFF1A273B) : const Color(0xFFF1F5F9);
    return Column(
      children: [
        _buildHeaderBar(
          context,
          hPad: hPad,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          textTheme: textTheme,
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 12, hPad, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 112,
                  decoration: BoxDecoration(
                    color: shimmerColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    for (var i = 0; i < 4; i++)
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: shimmerColor,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  height: 160,
                  decoration: BoxDecoration(
                    color: shimmerColor,
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  height: 82,
                  decoration: BoxDecoration(
                    color: shimmerColor,
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: null,
                  child: const Text('Loading...'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildUnavailableView({
    required double hPad,
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    return Column(
      children: [
        _buildHeaderBar(
          context,
          hPad: hPad,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          textTheme: textTheme,
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 32, hPad, 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF35181C)
                          : AppColors.errorBg,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.description_outlined,
                      color: AppColors.error,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Record unavailable',
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'This medical record is no longer available in your health locker.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: () => context.go('/records'),
                  icon: const Icon(LucideIcons.folderPlus, size: 17),
                  label: const Text('Back to Medical Records'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorView({
    required Object error,
    required double hPad,
    required bool isDark,
    required Color primaryColor,
    required Color surfaceColor,
    required Color borderColor,
    required Color subtleText,
    required TextTheme textTheme,
  }) {
    final isUnauthorized =
        error is AppException && error.type == AppErrorType.unauthorized;
    return Column(
      children: [
        _buildHeaderBar(
          context,
          hPad: hPad,
          surfaceColor: surfaceColor,
          borderColor: borderColor,
          primaryColor: primaryColor,
          textTheme: textTheme,
        ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(hPad, 32, hPad, 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF35181C)
                          : AppColors.errorBg,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isUnauthorized
                          ? LucideIcons.lockKeyhole
                          : LucideIcons.triangleAlert,
                      color: AppColors.error,
                      size: 26,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isUnauthorized
                      ? 'Sign-in required'
                      : "Couldn't load medical record",
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  isUnauthorized
                      ? 'Your session expired. Sign in again to view this medical record.'
                      : 'Something went wrong while retrieving this record. Please try again.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: primaryColor,
                    foregroundColor:
                        isDark ? AppColors.darkBackground : Colors.white,
                  ),
                  onPressed: isUnauthorized
                      ? () => context.go('/welcome')
                      : () => ref.invalidate(
                            recordDetailProvider(widget.recordId),
                          ),
                  child: Text(isUnauthorized ? 'Sign In Again' : 'Try Again'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  onPressed: () => context.go('/records'),
                  child: const Text('Back to Medical Records'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickActionCircle extends StatelessWidget {
  const _QuickActionCircle({
    super.key,
    required this.icon,
    required this.label,
    required this.isDark,
    required this.primaryColor,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isDark;
  final Color primaryColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3330)
                    : const Color(0xFFDDF7F0),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 19, color: primaryColor),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoDetailRow extends StatelessWidget {
  const _InfoDetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.borderColor,
    this.showDivider = true,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color borderColor;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, size: 16, color: subtleText),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: textTheme.labelSmall?.copyWith(
                        color: subtleText,
                        fontSize: 10.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (showDivider) Divider(height: 1, color: borderColor),
      ],
    );
  }
}
