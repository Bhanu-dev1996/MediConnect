import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_data.dart';

enum EmergencyContactAction { edit, setPrimary, copyPhone, remove }

Future<EmergencyContactAction?> showContactOptionsSheet(
  BuildContext context, {
  required EmergencyContactItem contact,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? AppColors.secondary : AppColors.primary;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;

  return showModalBottomSheet<EmergencyContactAction>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: contact.isPrimary
                      ? (isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD8F6EF))
                      : (isDark
                          ? const Color(0xFF2E1E4A)
                          : const Color(0xFFEDE9FE)),
                  child: Text(
                    contact.initials,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: contact.isPrimary
                          ? primary
                          : const Color(0xFF5B21B6),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        contact.name,
                        style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        contact.relationship,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: subtle,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(ctx).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ],
            ),
            const Divider(height: 20),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(LucideIcons.pencil, size: 19, color: subtle),
              title: const Text(
                'Edit Contact',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              onTap: () => Navigator.of(ctx).pop(EmergencyContactAction.edit),
            ),
            if (!contact.isPrimary)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.star_outline_rounded,
                  size: 21,
                  color: primary,
                ),
                title: const Text(
                  'Set as Primary Contact',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () =>
                    Navigator.of(ctx).pop(EmergencyContactAction.setPrimary),
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.copy_rounded, size: 19, color: subtle),
              title: const Text(
                'Copy Phone Number',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: Text(
                'Device clipboard',
                style: TextStyle(fontSize: 11, color: subtle),
              ),
              onTap: () =>
                  Navigator.of(ctx).pop(EmergencyContactAction.copyPhone),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(
                LucideIcons.trash2,
                size: 19,
                color: AppColors.error,
              ),
              title: const Text(
                'Remove Contact',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.error,
                ),
              ),
              onTap: () => Navigator.of(ctx).pop(EmergencyContactAction.remove),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool> showSetPrimaryConfirmSheet(
  BuildContext context, {
  required EmergencyContactItem contact,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? AppColors.secondary : AppColors.primary;
  final border = isDark ? AppColors.darkBorder : AppColors.border;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;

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
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD8F6EF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(Icons.star_outline_rounded, color: primary, size: 24),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Set as primary contact?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'This person will become your preferred emergency contact in Healora.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceAlt
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: isDark
                        ? const Color(0xFF2E1E4A)
                        : const Color(0xFFEDE9FE),
                    child: Text(
                      contact.initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF5B21B6),
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          contact.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          contact.relationship,
                          style: TextStyle(fontSize: 12, color: subtle),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Set as Primary'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<String?> showChoosePrimaryContactSheet(
  BuildContext context, {
  required List<EmergencyContactItem> contacts,
}) {
  final currentPrimary = contacts.where((c) => c.isPrimary).firstOrNull;
  var selectedId = currentPrimary?.id ?? contacts.first.id;

  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Choose Primary Contact',
                        style: Theme.of(sheetCtx)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Select the person you would prefer to contact first when you need support.',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtle),
                ),
                const SizedBox(height: 14),
                for (final c in contacts) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setSheetState(() => selectedId = c.id),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selectedId == c.id
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF))
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selectedId == c.id ? primary : border,
                          width: selectedId == c.id ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 19,
                            backgroundColor: selectedId == c.id
                                ? Colors.white
                                : (isDark
                                    ? const Color(0xFF2E1E4A)
                                    : const Color(0xFFEDE9FE)),
                            child: Text(
                              c.initials,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                                color: selectedId == c.id
                                    ? primary
                                    : const Color(0xFF5B21B6),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  c.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  '${c.relationship} · ${c.phone}',
                                  style: TextStyle(fontSize: 12, color: subtle),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            selectedId == c.id
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selectedId == c.id ? primary : subtle,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(selectedId),
                  child: const Text('Confirm Primary Contact'),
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

Future<void> showCallContactSheet(
  BuildContext context, {
  required EmergencyContactItem contact,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? AppColors.secondary : AppColors.primary;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;

  await showModalBottomSheet<void>(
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
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD8F6EF),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Icon(LucideIcons.phoneCall, color: primary, size: 21),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Call ${contact.name}?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              contact.phone,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: primary,
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              "This will open your device's phone dialer or copy the number to call ${contact.name}.",
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: contact.phone));
                if (ctx.mounted) Navigator.of(ctx).pop();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        '${contact.phone} copied — ready to dial ${contact.name}.',
                      ),
                    ),
                  );
                }
              },
              icon: const Icon(LucideIcons.phoneCall, size: 17),
              label: const Text('Open Phone Dialer'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool> showRemoveContactConfirmSheet(
  BuildContext context, {
  required EmergencyContactItem contact,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;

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
                  Icons.person_remove_outlined,
                  color: AppColors.error,
                  size: 22,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Remove emergency contact?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 4),
            Text(
              contact.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'This person will be removed from your saved emergency contacts.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
            ),
            if (contact.isPrimary) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF2B2412)
                      : const Color(0xFFFFFCEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF5A481B)
                        : const Color(0xFFFDE68A),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.warningText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'This is your primary emergency contact. You can choose another primary contact after removing this person.',
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: isDark
                                  ? AppColors.warning
                                  : AppColors.warningText,
                              fontSize: 11.5,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 18),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Remove Contact'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep Contact'),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

class CountryDialCode {
  const CountryDialCode({
    required this.name,
    required this.dialCode,
    required this.iso,
  });

  final String name;
  final String dialCode;
  final String iso;
}

const List<CountryDialCode> kCountryDialCodes = [
  CountryDialCode(name: 'India', dialCode: '+91', iso: 'IN'),
  CountryDialCode(name: 'United States', dialCode: '+1', iso: 'US'),
  CountryDialCode(name: 'United Kingdom', dialCode: '+44', iso: 'GB'),
  CountryDialCode(name: 'Australia', dialCode: '+61', iso: 'AU'),
  CountryDialCode(name: 'Canada', dialCode: '+1', iso: 'CA'),
  CountryDialCode(name: 'United Arab Emirates', dialCode: '+971', iso: 'AE'),
  CountryDialCode(name: 'Singapore', dialCode: '+65', iso: 'SG'),
];

Future<String?> showRelationshipPickerSheet(
  BuildContext context, {
  required String current,
}) async {
  var selected = kEmergencyRelationships.contains(current)
      ? current
      : kEmergencyRelationships.first;

  IconData iconForRel(String rel) => switch (rel) {
        'Spouse / Partner' => Icons.favorite_outline_rounded,
        'Mother' || 'Father' => LucideIcons.users,
        'Brother' || 'Sister' => Icons.people_outline_rounded,
        'Friend' => Icons.person_outline_rounded,
        'Caregiver' => LucideIcons.heartHandshake,
        _ => Icons.more_horiz_rounded,
      };

  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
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
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Select Relationship',
                        style: Theme.of(sheetCtx)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                Text(
                  'Choose how this person is related to you.',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtle),
                ),
                const SizedBox(height: 14),
                for (final rel in kEmergencyRelationships) ...[
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setSheetState(() => selected = rel),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected == rel
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF))
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected == rel ? primary : border,
                          width: selected == rel ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            iconForRel(rel),
                            size: 18,
                            color: selected == rel ? primary : subtle,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              rel,
                              style: TextStyle(
                                fontWeight: selected == rel
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected == rel ? primary : null,
                              ),
                            ),
                          ),
                          Icon(
                            selected == rel
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selected == rel ? primary : subtle,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(selected),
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

Future<CountryDialCode?> showCountryCodePickerSheet(
  BuildContext context, {
  required CountryDialCode current,
}) async {
  final searchCtrl = TextEditingController();
  var query = '';

  return showModalBottomSheet<CountryDialCode>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (sheetCtx) => StatefulBuilder(
      builder: (sheetCtx, setSheetState) {
        final isDark = Theme.of(sheetCtx).brightness == Brightness.dark;
        final primary = isDark ? AppColors.secondary : AppColors.primary;
        final border = isDark ? AppColors.darkBorder : AppColors.border;
        final subtle = Theme.of(sheetCtx).colorScheme.onSurfaceVariant;
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;

        final filtered = kCountryDialCodes.where((c) {
          if (query.isEmpty) return true;
          final q = query.toLowerCase();
          return c.name.toLowerCase().contains(q) ||
              c.dialCode.contains(q) ||
              c.iso.toLowerCase().contains(q);
        }).toList();

        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 24 + bottomInset),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Select Country Code',
                        style: Theme.of(sheetCtx)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                      icon: const Icon(Icons.close_rounded, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: searchCtrl,
                  decoration: InputDecoration(
                    hintText: 'Search country or calling code',
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    suffixIcon: query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              searchCtrl.clear();
                              setSheetState(() => query = '');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                  onChanged: (v) => setSheetState(() => query = v.trim()),
                ),
                const SizedBox(height: 12),
                for (final c in filtered)
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(sheetCtx).pop(c),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: current.name == c.name
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF))
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: current.name == c.name ? primary : border,
                          width: current.name == c.name ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            c.iso,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: subtle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              c.name,
                              style: TextStyle(
                                fontWeight: current.name == c.name
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color:
                                    current.name == c.name ? primary : null,
                              ),
                            ),
                          ),
                          Text(
                            c.dialCode,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: current.name == c.name ? primary : subtle,
                            ),
                          ),
                          if (current.name == c.name) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.check_rounded, size: 17, color: primary),
                          ],
                        ],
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

Future<bool> showReplacePrimaryContactSheet(
  BuildContext context, {
  required EmergencyContactItem existingPrimary,
  required String newName,
  required String newRelationship,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? AppColors.secondary : AppColors.primary;
  final border = isDark ? AppColors.darkBorder : AppColors.border;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
  final newInitials = EmergencyContactItem(
    id: '',
    name: newName.trim().isEmpty ? '?' : newName,
    relationship: newRelationship,
    phone: '',
  ).initials;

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
            Text(
              'Change your primary contact?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your current primary contact will be replaced by this person.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.darkSurfaceAlt
                    : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: border),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: const Color(0xFFE2E8F0),
                    child: Text(
                      existingPrimary.initials,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          existingPrimary.name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'Current primary · ${existingPrimary.relationship}',
                          style: TextStyle(fontSize: 11.5, color: subtle),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Icon(Icons.arrow_downward_rounded, size: 18),
            ),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3E3A)
                    : const Color(0xFFD8F6EF),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: primary),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 17,
                    backgroundColor: Colors.white,
                    child: Text(
                      newInitials,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                        color: primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          newName.trim().isEmpty ? 'New Contact' : newName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          'New primary · $newRelationship',
                          style: TextStyle(fontSize: 11.5, color: primary),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirm Change'),
            ),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showClearPrimaryConfirmSheet(BuildContext context) async {
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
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
                  Icons.star_outline_rounded,
                  color: Color(0xFFD97706),
                  size: 24,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Remove primary designation?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'This person will remain in your emergency contacts but will no longer be marked as your primary contact.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
            ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Confirm Change'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showDiscardContactChangesSheet(BuildContext context) async {
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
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
              'Discard your changes?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your unsaved contact information will be lost.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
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
