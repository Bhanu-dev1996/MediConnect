import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/features/profile/presentation/addresses_data.dart';

enum AddressOptionAction { setDefault, edit, copy, remove }

IconData iconForAddressCategory(String category) => switch (category) {
      'Home' => Icons.home_outlined,
      'Work' => Icons.work_outline_rounded,
      _ => LucideIcons.mapPin,
    };

({Color bg, Color fg}) colorsForAddressCategory(
  String category,
  bool isDark,
  Color primary,
) {
  return switch (category) {
    'Home' => (
        bg: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
        fg: primary,
      ),
    'Work' => (
        bg: isDark ? const Color(0xFF102A43) : const Color(0xFFE0F2FE),
        fg: AppColors.info,
      ),
    _ => (
        bg: isDark ? const Color(0xFF2E1E4A) : const Color(0xFFEDE9FE),
        fg: const Color(0xFF6D28D9),
      ),
  };
}

Future<AddressOptionAction?> showAddressOptionsSheet(
  BuildContext context, {
  required SavedAddressItem address,
}) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? AppColors.secondary : AppColors.primary;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
  final catStyle = colorsForAddressCategory(
    address.resolvedCategory,
    isDark,
    primary,
  );

  return showModalBottomSheet<AddressOptionAction>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: catStyle.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    iconForAddressCategory(address.resolvedCategory),
                    size: 19,
                    color: catStyle.fg,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${address.label} Address Options',
                        style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      Text(
                        address.formattedAddress,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: subtle,
                              fontSize: 11.5,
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
            const SizedBox(height: 14),
            if (!address.isDefault)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD8F6EF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: ListTile(
                  leading: Icon(LucideIcons.circleCheck, size: 19, color: primary),
                  title: Text(
                    'Set as Default Address',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: primary,
                      fontSize: 14,
                    ),
                  ),
                  onTap: () =>
                      Navigator.of(ctx).pop(AddressOptionAction.setDefault),
                ),
              ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              leading: Icon(LucideIcons.pencil, size: 18, color: subtle),
              title: const Text(
                'Edit Address',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              onTap: () => Navigator.of(ctx).pop(AddressOptionAction.edit),
            ),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 10),
              leading: Icon(Icons.copy_rounded, size: 18, color: subtle),
              title: const Text(
                'Copy Address',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              onTap: () => Navigator.of(ctx).pop(AddressOptionAction.copy),
            ),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF3A181B)
                    : const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(14),
              ),
              child: ListTile(
                leading: const Icon(
                  LucideIcons.trash2,
                  size: 18,
                  color: AppColors.error,
                ),
                title: const Text(
                  'Remove Address',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                    fontSize: 14,
                  ),
                ),
                onTap: () => Navigator.of(ctx).pop(AddressOptionAction.remove),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<bool> showSetDefaultAddressConfirmDialog(
  BuildContext context, {
  required SavedAddressItem address,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final primary = isDark ? AppColors.secondary : AppColors.primary;
  final border = isDark ? AppColors.darkBorder : AppColors.border;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
  final catStyle = colorsForAddressCategory(
    address.resolvedCategory,
    isDark,
    primary,
  );

  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF0E3E3A)
                  : const Color(0xFFD8F6EF),
              shape: BoxShape.circle,
            ),
            child: Icon(LucideIcons.circleCheck, color: primary, size: 22),
          ),
          const SizedBox(height: 14),
          Text(
            'Set ${address.label} as default address?',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'This address will be pre-selected when you book appointments or request services in Healora.',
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
                Icon(
                  iconForAddressCategory(address.resolvedCategory),
                  size: 18,
                  color: catStyle.fg,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        address.label,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        address.formattedAddress,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: subtle),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                  onPressed: () => Navigator.of(ctx).pop(false),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: const Text('Set Default'),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
  return res ?? false;
}

Future<String?> showChooseDefaultAddressSheet(
  BuildContext context, {
  required List<SavedAddressItem> addresses,
}) {
  final currentDefault = addresses.where((a) => a.isDefault).firstOrNull;
  var selectedId = currentDefault?.id ?? addresses.first.id;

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
                        'Choose Default Address',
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
                  'Select which address should be used by default.',
                  style: Theme.of(sheetCtx)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: subtle),
                ),
                const SizedBox(height: 14),
                for (final a in addresses)
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => setSheetState(() => selectedId = a.id),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: selectedId == a.id
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF))
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selectedId == a.id ? primary : border,
                          width: selectedId == a.id ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            iconForAddressCategory(a.resolvedCategory),
                            size: 19,
                            color: selectedId == a.id ? primary : subtle,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  a.label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                Text(
                                  a.formattedAddress,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      TextStyle(fontSize: 11.5, color: subtle),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            selectedId == a.id
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            color: selectedId == a.id ? primary : subtle,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.of(sheetCtx).pop(selectedId),
                  child: const Text('Confirm Default Address'),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

Future<bool> showRemoveAddressConfirmDialog(
  BuildContext context, {
  required SavedAddressItem address,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final border = isDark ? AppColors.darkBorder : AppColors.border;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;

  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFFEE2E2),
              shape: BoxShape.circle,
            ),
            child: Icon(
              address.isDefault
                  ? Icons.warning_amber_rounded
                  : LucideIcons.trash2,
              color: AppColors.error,
              size: 22,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            address.isDefault
                ? 'Remove your default address?'
                : 'Remove ${address.label} address?',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            address.isDefault
                ? '${address.label} is currently your default address. If you remove it, you will need to choose another default location.'
                : 'This saved location will be removed from your Healora profile. You can add it again later if needed.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: address.isDefault
                  ? (isDark
                      ? const Color(0xFF3A181B)
                      : const Color(0xFFFEF2F2))
                  : (isDark
                      ? AppColors.darkSurfaceAlt
                      : const Color(0xFFF8FAFC)),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: address.isDefault ? const Color(0xFFFCA5A5) : border,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  iconForAddressCategory(address.resolvedCategory),
                  size: 18,
                  color: address.isDefault ? AppColors.error : subtle,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            address.label,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          if (address.isDefault) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Default',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.error,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        address.formattedAddress,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: subtle),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (address.isDefault) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  minimumSize: const Size(0, 44),
                ),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Remove Default Address'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Cancel'),
              ),
            ),
          ] else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style:
                        OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Keep Address'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.error,
                      minimumSize: const Size(0, 44),
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Remove'),
                  ),
                ),
              ],
            ),
        ],
      ),
    ),
  );
  return res ?? false;
}

const List<String> kAddressCountries = [
  'India',
  'United States',
  'United Kingdom',
  'Canada',
  'Australia',
  'United Arab Emirates',
  'Singapore',
];

const List<String> kIndianStatesAndUTs = [
  'Telangana',
  'Andhra Pradesh',
  'Karnataka',
  'Tamil Nadu',
  'Maharashtra',
  'Delhi',
  'Kerala',
  'Gujarat',
  'Rajasthan',
  'Uttar Pradesh',
  'West Bengal',
  'Madhya Pradesh',
  'Bihar',
  'Punjab',
  'Haryana',
  'Odisha',
  'Assam',
  'Jharkhand',
  'Chhattisgarh',
  'Uttarakhand',
  'Himachal Pradesh',
  'Goa',
  'Jammu & Kashmir',
  'Ladakh',
  'Chandigarh',
  'Puducherry',
  'Arunachal Pradesh',
  'Manipur',
  'Meghalaya',
  'Mizoram',
  'Nagaland',
  'Sikkim',
  'Tripura',
  'Andaman and Nicobar Islands',
  'Dadra and Nagar Haveli and Daman and Diu',
  'Lakshadweep',
];

String? normalizeIndianStateName(String raw) {
  final clean = raw.trim();
  if (clean.isEmpty) return null;
  final lower = clean.toLowerCase();
  const aliases = <String, String>{
    'nct of delhi': 'Delhi',
    'new delhi': 'Delhi',
    'orissa': 'Odisha',
    'pondicherry': 'Puducherry',
    'jammu and kashmir': 'Jammu & Kashmir',
    'uttaranchal': 'Uttarakhand',
    'andaman & nicobar islands': 'Andaman and Nicobar Islands',
    'dadra & nagar haveli and daman & diu':
        'Dadra and Nagar Haveli and Daman and Diu',
    'daman and diu': 'Dadra and Nagar Haveli and Daman and Diu',
    'dadra and nagar haveli': 'Dadra and Nagar Haveli and Daman and Diu',
  };
  if (aliases.containsKey(lower)) return aliases[lower];
  for (final state in kIndianStatesAndUTs) {
    if (state.toLowerCase() == lower) return state;
  }
  return clean;
}

String countryCodePrefix(String country) => switch (country) {
      'India' => 'IN',
      'United States' => 'US',
      'United Kingdom' => 'GB',
      'Canada' => 'CA',
      'Australia' => 'AU',
      'United Arab Emirates' => 'AE',
      'Singapore' => 'SG',
      _ => 'IN',
    };

Future<String?> showCountryPickerSheet(
  BuildContext context, {
  required String current,
}) async {
  final searchCtrl = TextEditingController();
  var query = '';
  var selected = kAddressCountries.contains(current) ? current : 'India';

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
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;

        final filtered = kAddressCountries.where((c) {
          if (query.isEmpty) return true;
          return c.toLowerCase().contains(query.toLowerCase());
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
                        'Select Country',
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
                    hintText: 'Search country',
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
                    onTap: () => setSheetState(() => selected = c),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: selected == c
                            ? (isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF))
                            : null,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected == c ? primary : border,
                          width: selected == c ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Text(
                            countryCodePrefix(c),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                              color: subtle,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              c,
                              style: TextStyle(
                                fontWeight: selected == c
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected == c ? primary : null,
                              ),
                            ),
                          ),
                          if (selected == c)
                            Icon(LucideIcons.circleCheck,
                                size: 18, color: primary),
                        ],
                      ),
                    ),
                  ),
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

Future<String?> showStatePickerSheet(
  BuildContext context, {
  required String current,
}) async {
  final searchCtrl = TextEditingController();
  var query = '';
  var selected = current;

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
        final bottomInset = MediaQuery.of(sheetCtx).viewInsets.bottom;

        final filtered = kIndianStatesAndUTs.where((s) {
          if (query.isEmpty) return true;
          return s.toLowerCase().contains(query.toLowerCase());
        }).toList();

        return SafeArea(
          top: false,
          child: SizedBox(
            height: MediaQuery.of(sheetCtx).size.height * 0.68,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Select State',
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
                    'India · States & Union Territories',
                    style: Theme.of(sheetCtx)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: subtle),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: searchCtrl,
                    decoration: InputDecoration(
                      hintText: 'Search state or union territory',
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
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final s in filtered)
                          InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => setSheetState(() => selected = s),
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                color: selected == s
                                    ? (isDark
                                        ? const Color(0xFF0E3E3A)
                                        : const Color(0xFFD8F6EF))
                                    : null,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected == s ? primary : border,
                                  width: selected == s ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      s,
                                      style: TextStyle(
                                        fontWeight: selected == s
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: selected == s ? primary : null,
                                      ),
                                    ),
                                  ),
                                  if (selected == s)
                                    Icon(LucideIcons.circleCheck,
                                        size: 18, color: primary),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: selected.isEmpty
                        ? null
                        : () => Navigator.of(sheetCtx).pop(selected),
                    child: const Text('Confirm Selection'),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

Future<bool> showChangeCountryConfirmDialog(
  BuildContext context, {
  required String fromCountry,
  required String toCountry,
}) async {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  final border = isDark ? AppColors.darkBorder : AppColors.border;
  final subtle = Theme.of(context).colorScheme.onSurfaceVariant;

  final res = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: const BoxDecoration(
              color: Color(0xFFFEF3C7),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.public_rounded,
              color: Color(0xFFD97706),
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Change address country?',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            'Some address fields may need to be updated for the selected country.',
            textAlign: TextAlign.center,
            style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: border),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${countryCodePrefix(fromCountry)} $fromCountry',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward_rounded, size: 15),
                ),
                Text(
                  '${countryCodePrefix(toCountry)} $toCountry',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Change Country'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Keep Current Country'),
            ),
          ),
        ],
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showReplaceDefaultAddressSheet(
  BuildContext context, {
  required SavedAddressItem currentDefault,
  required String newLabel,
  required String newCategory,
  required String newAddressSummary,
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
            Text(
              'Change your default address?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your current preferred address will be replaced when you save this address.',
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
                  Icon(
                    iconForAddressCategory(currentDefault.resolvedCategory),
                    size: 18,
                    color: subtle,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Current Default · ${currentDefault.label}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Text(
                          currentDefault.formattedAddress,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                  Icon(
                    iconForAddressCategory(newCategory),
                    size: 18,
                    color: primary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'New Default · $newLabel',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: primary,
                          ),
                        ),
                        if (newAddressSummary.isNotEmpty)
                          Text(
                            newAddressSummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11.5, color: subtle),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style:
                        OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Confirm Change'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showClearDefaultDesignationSheet(BuildContext context) async {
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
              'Remove default designation?',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'This address will remain saved but will no longer be your preferred address.',
              textAlign: TextAlign.center,
              style: Theme.of(ctx).textTheme.bodySmall?.copyWith(color: subtle),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style:
                        OutlinedButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style:
                        FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Confirm Change'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
  return res ?? false;
}

Future<bool> showDiscardAddressChangesSheet(BuildContext context) async {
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
              'Your unsaved address information will be lost.',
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
