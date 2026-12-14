import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/profile/presentation/account_security_sheets.dart';
import 'package:mediconnect/features/profile/presentation/privacy_data_models.dart';

/// Detail modal sheet for inspecting any device App Permission.
Future<void> showAppPermissionDetailSheet(
  BuildContext context, {
  required AppPermissionInfo info,
  required IconData icon,
  required Future<void> Function() onOpenNotificationSettings,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final (badgeBg, badgeFg) = switch (info.status) {
    PermissionAccessStatus.allowed => (
        isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
        primaryColor,
      ),
    PermissionAccessStatus.limited => (
        isDark ? const Color(0xFF2B2110) : const Color(0xFFFEF3C7),
        AppColors.warningText,
      ),
    PermissionAccessStatus.denied || PermissionAccessStatus.restricted => (
        isDark ? const Color(0xFF2B1518) : const Color(0xFFFEE2E2),
        AppColors.error,
      ),
    PermissionAccessStatus.notAvailable => (
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
        subtleText,
      ),
  };

  await showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3330)
                      : const Color(0xFFE6F7F4),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, size: 24, color: primaryColor),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              info.title,
              textAlign: TextAlign.center,
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Center(
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  info.status.label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: badgeFg,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              info.detailDescription,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            if (info.hasNotificationShortcut) ...[
              OutlinedButton(
                onPressed: () async {
                  Navigator.of(sheetCtx).pop();
                  await onOpenNotificationSettings();
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(44),
                ),
                child: const Text('Open Notification Preferences'),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: () {
                Navigator.of(sheetCtx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Open device Settings > Apps > Healora > Permissions to adjust ${info.title}.',
                    ),
                  ),
                );
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Manage in Device Settings'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(),
              child: const Text('Close'),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Confirmation bottom sheet for clearing local temporary cache files.
Future<bool> showClearCacheSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final confirmed = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Clear temporary files?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'This removes temporary application files from this device. Your account and information stored securely online will not be deleted.',
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Clear Cache'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return confirmed ?? false;
}

/// Discard unsaved privacy toggle changes sheet.
Future<bool> showDiscardPrivacyChangesSheet(BuildContext context) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

  final discard = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    backgroundColor: surfaceColor,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetCtx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Discard unsaved changes?',
              style: Theme.of(sheetCtx)
                  .textTheme
                  .titleMedium
                  ?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Your unsaved preference changes will not be applied to your account. Operating system permission changes are independent.',
              style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(sheetCtx).pop(false),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: const Text('Keep Editing'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(sheetCtx).pop(true),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('Discard Changes'),
            ),
          ],
        ),
      ),
    ),
  );
  return discard ?? false;
}

/// Download My Data multi-step export flow screen (Categories -> Format ->
/// Confirm & Verify -> Preparing / Ready).
class DownloadMyDataScreen extends ConsumerStatefulWidget {
  const DownloadMyDataScreen({
    super.key,
    required this.userEmail,
    required this.isGoogleSignIn,
  });

  final String userEmail;
  final bool isGoogleSignIn;

  @override
  ConsumerState<DownloadMyDataScreen> createState() =>
      _DownloadMyDataScreenState();
}

class _DownloadMyDataScreenState extends ConsumerState<DownloadMyDataScreen> {
  static const List<String> _allCategories = [
    'Personal Profile',
    'Health Profile',
    'Health Readings',
    'Emergency Contacts',
    'Saved Addresses',
    'Appointments',
    'Medical Records',
    'Medications',
    'Account Preferences',
    'Transaction History',
  ];

  final Set<String> _selectedCategories = {..._allCategories};
  ExportFormat _selectedFormat = ExportFormat.zip;
  int _step = 1; // 1: Categories, 2: Format, 3: Export Ready
  bool _preparing = false;
  DataExportRecord? _createdRecord;

  Future<void> _confirmAndCreateExport() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : Colors.white;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: surfaceColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Request a copy of your data?',
                style: Theme.of(sheetCtx)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                'Your export may contain private personal and health information. Store it securely and share it only with people you trust.',
                style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.4),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_selectedCategories.length} categories · ${_selectedFormat.shortLabel}\nIdentity verification required',
                  style: TextStyle(fontSize: 12, color: subtleText, height: 1.4),
                ),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.of(sheetCtx).pop(true),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: const Text('Verify & Request Export'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => Navigator.of(sheetCtx).pop(false),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    if (!widget.isGoogleSignIn) {
      final verified = await showVerifyIdentitySheet(
        context,
        email: widget.userEmail,
      );
      if (!verified || !mounted) return;
    }

    setState(() {
      _step = 3;
      _preparing = true;
    });

    DataExportRecord record;
    if (!kUseMockData) {
      try {
        record = await ref.read(phase3ApiServiceProvider).createDataExport(
              format: _selectedFormat.name,
              formatLabel: _selectedFormat.shortLabel,
              categories: _selectedCategories.toList(),
            );
      } catch (_) {
        final now = DateTime.now();
        final expires = now.add(const Duration(days: 7));
        final sizeMb = (_selectedCategories.length * 0.48).toStringAsFixed(1);
        record = DataExportRecord(
          id: 'exp-${now.millisecondsSinceEpoch}',
          formatLabel: _selectedFormat.shortLabel,
          sizeLabel: '$sizeMb MB',
          requestedDate: DateFormat('MMM d, yyyy').format(now),
          expiresLabel: DateFormat('MMM d, yyyy').format(expires),
          categoriesCount: _selectedCategories.length,
        );
      }
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 650));
      final now = DateTime.now();
      final expires = now.add(const Duration(days: 7));
      final sizeMb = (_selectedCategories.length * 0.48).toStringAsFixed(1);
      record = DataExportRecord(
        id: 'exp-${now.millisecondsSinceEpoch}',
        formatLabel: _selectedFormat.shortLabel,
        sizeLabel: '$sizeMb MB',
        requestedDate: DateFormat('MMM d, yyyy').format(now),
        expiresLabel: DateFormat('MMM d, yyyy').format(expires),
        categoriesCount: _selectedCategories.length,
      );
    }
    await saveDataExportRecord(record);

    if (!mounted) return;
    setState(() {
      _preparing = false;
      _createdRecord = record;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    final title = switch (_step) {
      1 => 'Select Categories',
      2 => 'Export Format',
      _ => 'Data Export',
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: SizedBox(
                height: 44,
                child: Row(
                  children: [
                    Material(
                      color: surfaceColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(color: borderColor),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (_step == 2) {
                            setState(() => _step = 1);
                          } else {
                            Navigator.of(context).pop(_createdRecord != null);
                          }
                        },
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    const SizedBox(width: 40),
                  ],
                ),
              ),
            ),
            if (_step == 1)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    const Text(
                      'Take your information with you.',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Request a copy of the information associated with your Healora account.',
                      style: TextStyle(fontSize: 13, color: subtleText),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < _allCategories.length; i++) ...[
                            Builder(
                              builder: (context) {
                                final cat = _allCategories[i];
                                final checked =
                                    _selectedCategories.contains(cat);
                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      if (checked &&
                                          _selectedCategories.length > 1) {
                                        _selectedCategories.remove(cat);
                                      } else {
                                        _selectedCategories.add(cat);
                                      }
                                    });
                                  },
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 13,
                                    ),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            cat,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        Icon(
                                          checked
                                              ? Icons.check_circle_rounded
                                              : Icons
                                                  .radio_button_unchecked_rounded,
                                          size: 20,
                                          color: checked
                                              ? primaryColor
                                              : borderColor,
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (i != _allCategories.length - 1)
                              Divider(height: 1, color: borderColor),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              )
            else if (_step == 2)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  children: [
                    const Text(
                      'Choose export format',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final fmt in ExportFormat.values) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Material(
                          color: _selectedFormat == fmt
                              ? (isDark
                                  ? const Color(0xFF0E3330)
                                  : const Color(0xFFE6F7F4))
                              : surfaceColor,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: _selectedFormat == fmt
                                  ? primaryColor
                                  : borderColor,
                              width: _selectedFormat == fmt ? 1.5 : 1,
                            ),
                          ),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => setState(() => _selectedFormat = fmt),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          fmt.title,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          fmt.subtitle,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: subtleText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    _selectedFormat == fmt
                                        ? Icons.check_circle_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 20,
                                    color: _selectedFormat == fmt
                                        ? primaryColor
                                        : borderColor,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              )
            else
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3330)
                                  : const Color(0xFFE6F7F4),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _preparing
                                  ? LucideIcons.archive
                                  : LucideIcons.check,
                              size: 24,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFE6F7F4),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              _preparing ? 'Processing' : 'Ready to Download',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: primaryColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _preparing
                                ? 'Preparing your data.'
                                : 'Your data is ready.',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _preparing
                                ? 'Packaging your ${_selectedCategories.length} selected categories into a ${_selectedFormat.shortLabel}.'
                                : 'healora-export.${_selectedFormat.name} · ${_createdRecord?.sizeLabel ?? '4.8 MB'}\nExpires ${_createdRecord?.expiresLabel ?? ''}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: subtleText,
                              height: 1.4,
                            ),
                          ),
                          if (_preparing) ...[
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: const LinearProgressIndicator(
                                minHeight: 6,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 18),
              child: FilledButton(
                onPressed: _preparing
                    ? null
                    : () async {
                        if (_step == 1) {
                          setState(() => _step = 2);
                        } else if (_step == 2) {
                          _confirmAndCreateExport();
                        } else {
                          final record = _createdRecord;
                          var copiedJson = false;
                          if (record != null && !kUseMockData) {
                            try {
                              final bundle = await ref
                                  .read(phase3ApiServiceProvider)
                                  .downloadDataExport(record.id);
                              await Clipboard.setData(
                                ClipboardData(
                                  text: const JsonEncoder.withIndent('  ')
                                      .convert(bundle),
                                ),
                              );
                              copiedJson = true;
                            } catch (_) {}
                          }
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                copiedJson
                                    ? 'Export archive (${record?.formatLabel ?? 'ZIP'}) downloaded and JSON copied to clipboard.'
                                    : 'Export archive (${record?.formatLabel ?? 'ZIP'}) downloaded.',
                              ),
                            ),
                          );
                          Navigator.of(context).pop(true);
                        }
                      },
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                ),
                child: Text(
                  switch (_step) {
                    1 => 'Continue (${_selectedCategories.length} selected)',
                    2 => 'Continue',
                    _ => _preparing ? 'Preparing Export...' : 'Download Export',
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Data Export History screen matching Strip 6 frame 6 & Strip 7 frame 1.
class DataExportHistoryScreen extends ConsumerStatefulWidget {
  const DataExportHistoryScreen({super.key});

  @override
  ConsumerState<DataExportHistoryScreen> createState() =>
      _DataExportHistoryScreenState();
}

class _DataExportHistoryScreenState
    extends ConsumerState<DataExportHistoryScreen> {
  List<DataExportRecord> _records = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var items = await loadDataExports();
    if (!kUseMockData) {
      try {
        items = await ref.read(phase3ApiServiceProvider).fetchDataExports();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _records = items;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text('Data Export History')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3330)
                                : const Color(0xFFE6F7F4),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.folder,
                            size: 24,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'No data exports yet.',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Your requested data exports will appear here.',
                          style: TextStyle(fontSize: 13, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _records.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final r = _records[index];
                    final expired = r.status == ExportStatus.expired;
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r.formatLabel} · ${r.sizeLabel}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Requested ${r.requestedDate} · Expires ${r.expiresLabel}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: subtleText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (expired)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurfaceAlt
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                'Expired',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: subtleText,
                                ),
                              ),
                            )
                          else
                            FilledButton(
                              onPressed: () async {
                                var copiedJson = false;
                                if (!kUseMockData) {
                                  try {
                                    final bundle = await ref
                                        .read(phase3ApiServiceProvider)
                                        .downloadDataExport(r.id);
                                    await Clipboard.setData(
                                      ClipboardData(
                                        text: const JsonEncoder.withIndent('  ')
                                            .convert(bundle),
                                      ),
                                    );
                                    copiedJson = true;
                                  } catch (_) {}
                                }
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      copiedJson
                                          ? 'Downloaded ${r.formatLabel} (${r.sizeLabel}) and copied JSON to clipboard.'
                                          : 'Downloading ${r.formatLabel} (${r.sizeLabel})...',
                                    ),
                                  ),
                                );
                              },
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 36),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                              ),
                              child: const Text('Download'),
                            ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

/// Privacy Preference History screen matching Strip 7 frames 5-6.
class PrivacyPreferenceHistoryScreen extends ConsumerStatefulWidget {
  const PrivacyPreferenceHistoryScreen({super.key});

  @override
  ConsumerState<PrivacyPreferenceHistoryScreen> createState() =>
      _PrivacyPreferenceHistoryScreenState();
}

class _PrivacyPreferenceHistoryScreenState
    extends ConsumerState<PrivacyPreferenceHistoryScreen> {
  List<PrivacyPreferenceHistoryItem> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var list = await loadPrivacyHistory();
    if (!kUseMockData) {
      try {
        list = await ref.read(phase3ApiServiceProvider).fetchPrivacyHistory();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      _items = list;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(title: const Text('Preference History')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3330)
                                : const Color(0xFFE6F7F4),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.history,
                            size: 24,
                            color: primaryColor,
                          ),
                        ),
                        const SizedBox(height: 14),
                        const Text(
                          'No preference changes yet.',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Recorded changes to your optional privacy preferences will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: subtleText),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = _items[index];
                    return Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${item.dateLabel} · ${item.policyVersion}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: subtleText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: item.enabled
                                  ? (isDark
                                      ? const Color(0xFF0E3E3A)
                                      : const Color(0xFFE6F7F4))
                                  : (isDark
                                      ? AppColors.darkSurfaceAlt
                                      : const Color(0xFFF1F5F9)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              item.enabled ? 'Enabled' : 'Disabled',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: item.enabled ? primaryColor : subtleText,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}

/// Reusable navigation shortcut helper for Privacy & Data links.
void pushPrivacyTarget(BuildContext context, String routePath) {
  final router = GoRouter.maybeOf(context);
  if (router != null) {
    router.push(routePath);
  }
}
