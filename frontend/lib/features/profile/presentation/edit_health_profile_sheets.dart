import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_date_picker.dart';
import 'package:mediconnect/features/profile/presentation/health_profile_data.dart';

Future<String?> showBloodGroupPickerSheet(
  BuildContext context, {
  required String current,
}) async {
  var tempSelection = current.isEmpty ? 'O+' : current;
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
  final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
  final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
  final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
  final textTheme = Theme.of(context).textTheme;

  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        Widget buildOptionCard(String option) {
          final selected = tempSelection == option;
          return InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setSheetState(() => tempSelection = option),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              decoration: BoxDecoration(
                color: selected
                    ? (isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFD8F6EF))
                    : surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: selected ? primaryColor : borderColor,
                  width: selected ? 1.5 : 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    option,
                    style: textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: selected ? primaryColor : null,
                    ),
                  ),
                  if (selected)
                    Icon(
                      LucideIcons.circleCheck,
                      size: 18,
                      color: primaryColor,
                    ),
                ],
              ),
            ),
          );
        }

        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select Blood Group',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose your blood group if known.',
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 16),
                for (var i = 0; i < kHealthBloodGroups.length; i += 2) ...[
                  Row(
                    children: [
                      Expanded(child: buildOptionCard(kHealthBloodGroups[i])),
                      const SizedBox(width: 10),
                      Expanded(
                        child: buildOptionCard(kHealthBloodGroups[i + 1]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ],
                buildOptionCard('Unknown'),
                const SizedBox(height: 10),
                buildOptionCard('Prefer not to provide'),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(tempSelection),
                  child: const Text('Confirm Selection'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<({bool updated, double? weight})> showUpdateWeightSheet(
  BuildContext context, {
  required double? currentWeight,
}) async {
  final weightCtrl = TextEditingController(
    text: currentWeight != null ? currentWeight.toStringAsFixed(1) : '',
  );
  final result = await showModalBottomSheet<({bool updated, double? weight})>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) {
      final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Update Weight',
                style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                'Weight helps calculate your informational BMI preview.',
                style: Theme.of(sheetCtx).textTheme.bodySmall?.copyWith(
                      color: Theme.of(sheetCtx).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: weightCtrl,
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Weight',
                  suffixText: 'kg',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final trimmed = weightCtrl.text.trim();
                  if (trimmed.isEmpty) {
                    Navigator.of(sheetCtx).pop((updated: true, weight: null));
                    return;
                  }
                  final parsed = double.tryParse(trimmed);
                  if (parsed == null || parsed < 10 || parsed > 350) {
                    ScaffoldMessenger.of(sheetCtx).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Please enter a valid weight (10–350 kg).'),
                      ),
                    );
                    return;
                  }
                  Navigator.of(sheetCtx).pop((updated: true, weight: parsed));
                },
                child: const Text('Save Weight'),
              ),
              const SizedBox(height: 6),
              TextButton(
                onPressed: () {
                  Navigator.of(sheetCtx).pop((updated: false, weight: null));
                  if (GoRouter.maybeOf(context) != null) {
                    context.push('/health-overview');
                  }
                },
                child: const Text('Open Health Overview instead'),
              ),
            ],
          ),
        ),
      );
    },
  );
  return result ?? (updated: false, weight: currentWeight);
}

Future<bool> showReportingStatusChangeConfirmSheet(
  BuildContext context, {
  required String sectionTitle,
  required String targetStatusLabel,
  required String itemNoun,
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD97706),
                  size: 24,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Change reporting status?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Switching $sectionTitle to $targetStatusLabel will clear your listed $itemNoun when you save.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirm Change'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text('Keep Listed $sectionTitle'),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showRemoveEntryConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String removeLabel,
  required String keepLabel,
}) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(
                  LucideIcons.trash2,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(removeLabel),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(keepLabel),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showDiscardHealthChangesSheet(BuildContext context) async {
  final res = await showModalBottomSheet<bool>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Icon(
                  Icons.edit_off_rounded,
                  color: Color(0xFFD97706),
                  size: 22,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Discard unsaved changes?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'You have made edits to your health profile that haven’t been saved yet. If you leave now, those changes will be lost.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep Editing'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
              ),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Discard Changes'),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<AllergyDetail?> showAllergyEditorSheet(
  BuildContext context, {
  AllergyDetail? initial,
}) async {
  final isEditing = initial != null;
  final nameCtrl = TextEditingController(text: initial?.name ?? '');
  final reactionCtrl = TextEditingController(text: initial?.reaction ?? '');
  final notesCtrl = TextEditingController(text: initial?.notes ?? '');
  var category = initial?.category ?? 'Environmental';
  var severity = initial?.severity ?? 'Mild';
  String? nameError;

  return showModalBottomSheet<AllergyDetail>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeaderRow(
                  title: isEditing ? 'Edit Allergy' : 'Add Allergy',
                  onClose: () => Navigator.of(sheetCtx).pop(),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Allergen name *'),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: 'Enter allergen name',
                    errorText: nameError,
                  ),
                  onChanged: (_) {
                    if (nameError != null) setSheetState(() => nameError = null);
                  },
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Allergy category'),
                _PillSelectorGroup(
                  options: const [
                    'Medication',
                    'Food',
                    'Environmental',
                    'Insect',
                    'Other',
                    'Unknown',
                  ],
                  selected: category,
                  onSelect: (v) => setSheetState(() => category = v),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Reported severity'),
                _PillSelectorGroup(
                  options: const ['Mild', 'Moderate', 'Severe', 'Unknown'],
                  selected: severity,
                  onSelect: (v) => setSheetState(() => severity = v),
                ),
                const SizedBox(height: 14),
                _FieldLabel(
                  isEditing ? 'Reaction' : 'Reaction (Optional)',
                ),
                TextField(
                  controller: reactionCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Describe the reaction you experienced.',
                  ),
                ),
                if (!isEditing) ...[
                  const SizedBox(height: 14),
                  const _FieldLabel('Additional notes (Optional)'),
                  TextField(
                    controller: notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Add any helpful context.',
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    final trimmed = nameCtrl.text.trim();
                    if (trimmed.isEmpty) {
                      setSheetState(
                        () => nameError = 'Allergen name is required.',
                      );
                      return;
                    }
                    Navigator.of(sheetCtx).pop(
                      AllergyDetail(
                        name: trimmed,
                        category: category,
                        reaction: reactionCtrl.text.trim().isEmpty
                            ? 'Mild reaction'
                            : reactionCtrl.text.trim(),
                        severity: severity,
                        notes: notesCtrl.text.trim(),
                      ),
                    );
                  },
                  child: Text(isEditing ? 'Update Allergy' : 'Add Allergy'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<ConditionItem?> showConditionEditorSheet(
  BuildContext context, {
  ConditionItem? initial,
}) async {
  final isEditing = initial != null;
  final nameCtrl = TextEditingController(text: initial?.name ?? '');
  final notesCtrl = TextEditingController(text: initial?.notes ?? '');
  var status = initial?.status ?? 'Ongoing';
  var precision = initial == null
      ? 'Year only'
      : (initial.reportedSince == 'Unknown'
          ? 'Unknown'
          : (RegExp(r'^\d{4}$').hasMatch(initial.reportedSince)
              ? 'Year only'
              : 'Exact date'));
  var dateLabel = initial?.reportedSince ?? '${DateTime.now().year}';
  String? nameError;

  Future<void> pickExactDate(StateSetter setSheetState) async {
    final now = DateTime.now();
    final picked = await showHealoraDatePicker(
      context: context,
      title: 'Diagnosis Date',
      initialDate: now,
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked != null) {
      setSheetState(() {
        precision = 'Exact date';
        dateLabel = DateFormat('d MMM y').format(picked);
      });
    }
  }

  Future<void> pickYearOnly(StateSetter setSheetState) async {
    final currentYear = DateTime.now().year;
    final years = List<int>.generate(12, (i) => currentYear - i);
    var selectedYear = int.tryParse(dateLabel) ?? currentYear;

    final chosen = await showModalBottomSheet<int>(
      context: context,
      builder: (yCtx) => StatefulBuilder(
        builder: (yCtx, setYState) {
          final isDark = Theme.of(yCtx).brightness == Brightness.dark;
          final primary = isDark ? AppColors.secondary : AppColors.primary;
          final border = isDark ? AppColors.darkBorder : AppColors.border;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SheetHeaderRow(
                    title: 'Diagnosis Year',
                    onClose: () => Navigator.of(yCtx).pop(),
                  ),
                  const SizedBox(height: 12),
                  GridView.count(
                    crossAxisCount: 3,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 2.3,
                    children: [
                      for (final y in years)
                        InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => setYState(() => selectedYear = y),
                          child: Container(
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: selectedYear == y
                                  ? (isDark
                                      ? const Color(0xFF0E3E3A)
                                      : const Color(0xFFD8F6EF))
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selectedYear == y ? primary : border,
                                width: selectedYear == y ? 1.5 : 1,
                              ),
                            ),
                            child: Text(
                              '$y',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color: selectedYear == y ? primary : null,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(yCtx).pop(selectedYear),
                    child: const Text('Confirm Year'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (chosen != null) {
      setSheetState(() {
        precision = 'Year only';
        dateLabel = '$chosen';
      });
    }
  }

  return showModalBottomSheet<ConditionItem>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeaderRow(
                  title: isEditing ? 'Edit Condition' : 'Add Medical Condition',
                  onClose: () => Navigator.of(sheetCtx).pop(),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Condition name *'),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: 'Enter condition name',
                    errorText: nameError,
                  ),
                  onChanged: (_) {
                    if (nameError != null) setSheetState(() => nameError = null);
                  },
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Current status'),
                _PillSelectorGroup(
                  options: const ['Ongoing', 'Resolved', 'Unknown'],
                  selected: status,
                  onSelect: (v) => setSheetState(() => status = v),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Diagnosis date precision'),
                _PillSelectorGroup(
                  options: const ['Exact date', 'Year only', 'Unknown'],
                  selected: precision,
                  onSelect: (v) {
                    setSheetState(() {
                      precision = v;
                      if (v == 'Unknown') {
                        dateLabel = 'Unknown';
                      }
                    });
                    if (v == 'Exact date') {
                      pickExactDate(setSheetState);
                    } else if (v == 'Year only') {
                      pickYearOnly(setSheetState);
                    }
                  },
                ),
                if (precision != 'Unknown') ...[
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => precision == 'Exact date'
                        ? pickExactDate(setSheetState)
                        : pickYearOnly(setSheetState),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: precision == 'Exact date'
                            ? 'Diagnosis date'
                            : 'Diagnosis year',
                        suffixIcon: const Icon(LucideIcons.calendar, size: 17),
                      ),
                      child: Text(dateLabel),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                const _FieldLabel('Additional notes (Optional)'),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Optional personal notes',
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    final trimmed = nameCtrl.text.trim();
                    if (trimmed.isEmpty) {
                      setSheetState(
                        () => nameError = 'Condition name is required.',
                      );
                      return;
                    }
                    Navigator.of(sheetCtx).pop(
                      ConditionItem(
                        name: trimmed,
                        reportedSince:
                            precision == 'Unknown' ? 'Unknown' : dateLabel,
                        status: status,
                        notes: notesCtrl.text.trim(),
                      ),
                    );
                  },
                  child: Text(isEditing ? 'Update Condition' : 'Add Condition'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<({SurgeryItem? item, bool deleted})> showSurgeryEditorSheet(
  BuildContext context, {
  SurgeryItem? initial,
}) async {
  final isEditing = initial != null;
  final nameCtrl = TextEditingController(text: initial?.name ?? '');
  final dateCtrl = TextEditingController(
    text: initial?.year == 'Unknown' ? '' : (initial?.year ?? ''),
  );
  final facilityCtrl = TextEditingController(text: initial?.hospital ?? '');
  final notesCtrl = TextEditingController(text: initial?.notes ?? '');
  var dateUnknown = initial?.year == 'Unknown';
  String? nameError;

  final res =
      await showModalBottomSheet<({SurgeryItem? item, bool deleted})>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeaderRow(
                  title: isEditing ? 'Edit Procedure' : 'Add Procedure',
                  onClose: () => Navigator.of(sheetCtx).pop(),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Procedure name *'),
                TextField(
                  controller: nameCtrl,
                  decoration: InputDecoration(
                    hintText: 'Enter surgery or procedure name',
                    errorText: nameError,
                  ),
                  onChanged: (_) {
                    if (nameError != null) setSheetState(() => nameError = null);
                  },
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Procedure date or year'),
                TextField(
                  controller: dateCtrl,
                  enabled: !dateUnknown,
                  decoration: const InputDecoration(
                    hintText: 'e.g. 2018 or 14 Mar 2018',
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: dateUnknown,
                  title: const Text('Date unknown'),
                  onChanged: (v) =>
                      setSheetState(() => dateUnknown = v ?? false),
                ),
                const SizedBox(height: 8),
                const _FieldLabel('Hospital or facility name (Optional)'),
                TextField(
                  controller: facilityCtrl,
                  decoration: const InputDecoration(
                    hintText: 'Enter hospital or clinic name',
                  ),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Additional notes (Optional)'),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Optional personal notes',
                  ),
                ),
                if (isEditing) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(
                        color: AppColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    onPressed: () => Navigator.of(sheetCtx)
                        .pop((item: null, deleted: true)),
                    icon: const Icon(LucideIcons.trash2, size: 17),
                    label: const Text('Remove Procedure'),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    final trimmed = nameCtrl.text.trim();
                    if (trimmed.isEmpty) {
                      setSheetState(
                        () => nameError = 'Procedure name is required.',
                      );
                      return;
                    }
                    final resolvedDate = dateUnknown
                        ? 'Unknown'
                        : (dateCtrl.text.trim().isEmpty
                            ? '${DateTime.now().year}'
                            : dateCtrl.text.trim());
                    Navigator.of(sheetCtx).pop(
                      (
                        item: SurgeryItem(
                          name: trimmed,
                          year: resolvedDate,
                          hospital: facilityCtrl.text.trim(),
                          notes: notesCtrl.text.trim(),
                        ),
                        deleted: false,
                      ),
                    );
                  },
                  child: Text(isEditing ? 'Save Changes' : 'Add Procedure'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  return res ?? (item: null, deleted: false);
}

Future<({FamilyHistoryItem? item, bool deleted})> showFamilyHistoryEditorSheet(
  BuildContext context, {
  FamilyHistoryItem? initial,
}) async {
  final isEditing = initial != null;
  final condCtrl = TextEditingController(text: initial?.condition ?? '');
  final notesCtrl = TextEditingController(text: initial?.notes ?? '');
  const relations = ['Mother', 'Father', 'Sibling', 'Grandparent', 'Other'];
  var selectedRel = initial != null
      ? (relations.firstWhere(
          (r) =>
              initial.relationship.toLowerCase().contains(r.toLowerCase()),
          orElse: () => 'Other',
        ))
      : 'Mother';
  String? condError;

  final res =
      await showModalBottomSheet<({FamilyHistoryItem? item, bool deleted})>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeaderRow(
                  title: isEditing ? 'Edit Family History' : 'Add Family History',
                  onClose: () => Navigator.of(sheetCtx).pop(),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Condition *'),
                TextField(
                  controller: condCtrl,
                  decoration: InputDecoration(
                    hintText: 'e.g. Type 2 Diabetes, Heart Disease',
                    errorText: condError,
                  ),
                  onChanged: (_) {
                    if (condError != null) setSheetState(() => condError = null);
                  },
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Relationship *'),
                _PillSelectorGroup(
                  options: relations,
                  selected: selectedRel,
                  solidWhenSelected: true,
                  onSelect: (v) => setSheetState(() => selectedRel = v),
                ),
                const SizedBox(height: 14),
                const _FieldLabel('Additional notes (Optional)'),
                TextField(
                  controller: notesCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    hintText: 'Optional personal notes',
                  ),
                ),
                if (isEditing) ...[
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      side: BorderSide(
                        color: AppColors.error.withValues(alpha: 0.4),
                      ),
                    ),
                    onPressed: () => Navigator.of(sheetCtx)
                        .pop((item: null, deleted: true)),
                    icon: const Icon(LucideIcons.trash2, size: 17),
                    label: const Text('Remove Entry'),
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: () {
                    final trimmed = condCtrl.text.trim();
                    if (trimmed.isEmpty) {
                      setSheetState(
                        () => condError = 'Condition name is required.',
                      );
                      return;
                    }
                    final formattedRel = switch (selectedRel) {
                      'Mother' => 'Mother (Parent)',
                      'Father' => 'Father (Parent)',
                      'Sibling' => 'Sibling',
                      'Grandparent' => 'Grandparent',
                      _ => 'Other',
                    };
                    Navigator.of(sheetCtx).pop(
                      (
                        item: FamilyHistoryItem(
                          condition: trimmed,
                          relationship: formattedRel,
                          notes: notesCtrl.text.trim(),
                        ),
                        deleted: false,
                      ),
                    );
                  },
                  child: Text(isEditing ? 'Save Changes' : 'Add Entry'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
  return res ?? (item: null, deleted: false);
}

Future<String?> showDietaryPreferencesSheet(
  BuildContext context, {
  required String current,
}) async {
  const options = [
    'No specific diet',
    'Vegetarian',
    'Vegan',
    'Gluten-free',
    'Low-sodium',
    'Dairy-free',
    'Halal / Kosher',
  ];
  final initialParts = current
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toSet();
  final selected = <String>{
    for (final p in initialParts)
      if (options.contains(p)) p,
  };
  if (selected.isEmpty) selected.add('No specific diet');

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primary = isDark ? AppColors.secondary : AppColors.primary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final subtle = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SheetHeaderRow(
                  title: 'Dietary Preferences',
                  onClose: () => Navigator.of(sheetCtx).pop(),
                ),
                const SizedBox(height: 4),
                Text(
                  'Select any dietary preferences or restrictions that apply to you.',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtle),
                ),
                const SizedBox(height: 14),
                for (final opt in options) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setSheetState(() {
                      if (opt == 'No specific diet') {
                        selected
                          ..clear()
                          ..add('No specific diet');
                      } else {
                        selected.remove('No specific diet');
                        if (selected.contains(opt)) {
                          selected.remove(opt);
                          if (selected.isEmpty) {
                            selected.add('No specific diet');
                          }
                        } else {
                          selected.add(opt);
                        }
                      }
                    }),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected.contains(opt)
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF))
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected.contains(opt) ? primary : border,
                          width: selected.contains(opt) ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              opt,
                              style: TextStyle(
                                fontWeight: selected.contains(opt)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected.contains(opt) ? primary : null,
                              ),
                            ),
                          ),
                          Icon(
                            selected.contains(opt)
                                ? Icons.check_box_rounded
                                : Icons.check_box_outline_blank_rounded,
                            color: selected.contains(opt) ? primary : subtle,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () {
                    final joined = selected.contains('No specific diet')
                        ? 'No specific preference'
                        : selected.join(', ');
                    Navigator.of(sheetCtx).pop(joined);
                  },
                  child: const Text('Apply Selection'),
                ),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => setSheetState(() {
                    selected
                      ..clear()
                      ..add('No specific diet');
                  }),
                  child: const Text('Clear All'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

class _SheetHeaderRow extends StatelessWidget {
  const _SheetHeaderRow({required this.title, required this.onClose});

  final String title;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        IconButton(
          visualDensity: VisualDensity.compact,
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded, size: 20),
        ),
      ],
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _PillSelectorGroup extends StatelessWidget {
  const _PillSelectorGroup({
    required this.options,
    required this.selected,
    required this.onSelect,
    this.solidWhenSelected = false,
  });

  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelect;
  final bool solidWhenSelected;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.secondary : AppColors.primary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final opt in options)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => onSelect(opt),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
              decoration: BoxDecoration(
                color: selected == opt
                    ? (solidWhenSelected
                        ? primary
                        : (isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFD8F6EF)))
                    : null,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: selected == opt ? primary : border,
                  width: selected == opt ? 1.4 : 1,
                ),
              ),
              child: Text(
                opt,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight:
                      selected == opt ? FontWeight.w700 : FontWeight.w500,
                  color: selected == opt
                      ? (solidWhenSelected ? Colors.white : primary)
                      : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
