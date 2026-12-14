import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/edit_health_profile_screen.dart';
import 'package:mediconnect/features/profile/presentation/health_profile_data.dart';
import 'package:mediconnect/features/profile/presentation/profile_sheets.dart';
import 'package:shared_preferences/shared_preferences.dart';

class HealthProfileScreen extends ConsumerStatefulWidget {
  const HealthProfileScreen({super.key});

  @override
  ConsumerState<HealthProfileScreen> createState() =>
      _HealthProfileScreenState();
}

class _HealthProfileScreenState extends ConsumerState<HealthProfileScreen> {
  HealthProfileData _data = HealthProfileData.defaults();
  int _emergencyCount = 0;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final patient = ref.read(authControllerProvider).value;
    if (patient == null) return;
    final loaded = await HealthProfileData.loadForUser(patient.id);
    _data = loaded;
    await _refreshEmergencyCount(patient.id);
    if (mounted) setState(() {});
  }

  Future<void> _refreshEmergencyCount(
    String userId, [
    SharedPreferences? existingPrefs,
  ]) async {
    final prefs = existingPrefs ?? await SharedPreferences.getInstance();
    final raw = prefs.getString('healora_emergency_contacts_$userId');
    var count = 0;
    if (raw != null && raw.isNotEmpty) {
      try {
        count = (jsonDecode(raw) as List<dynamic>).length;
      } catch (_) {}
    }
    if (mounted) {
      setState(() => _emergencyCount = count);
    }
  }

  Future<void> _openEditHealthProfile([String section = 'basic']) async {
    if (GoRouter.maybeOf(context) != null) {
      await context.push('/profile/health-profile/edit?section=$section');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<bool>(
          builder: (_) => EditHealthProfileScreen(initialSection: section),
        ),
      );
    }
    await _loadData();
  }

  Future<void> _openAddFamilyMemberDialog() async {
    final nameCtrl = TextEditingController();
    final relationCtrl = TextEditingController();
    var bg = 'O+';

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Family Member'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: const Key('familyNameField'),
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('familyRelationField'),
                controller: relationCtrl,
                decoration: const InputDecoration(
                  labelText: 'Relationship (e.g., Spouse, Parent)',
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: bg,
                decoration: const InputDecoration(labelText: 'Blood group'),
                items: kHealthBloodGroups
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setDialogState(() => bg = v);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('saveFamilyButton'),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );

    if (added == true && nameCtrl.text.trim().length >= 2 && mounted) {
      await ref.read(authControllerProvider.notifier).addFamilyMember(
            FamilyMember(
              id: 'fam-${DateTime.now().millisecondsSinceEpoch}',
              fullName: nameCtrl.text.trim(),
              relationship: relationCtrl.text.trim().isEmpty
                  ? 'Dependent'
                  : relationCtrl.text.trim(),
              bloodGroup: bg,
            ),
          );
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

    final parsedUpdated = DateTime.tryParse(_data.lastUpdatedIso);
    final updatedLabel = parsedUpdated != null
        ? DateFormat('dd MMMM y').format(parsedUpdated)
        : '09 December 2026';
    final shortUpdated = parsedUpdated != null
        ? DateFormat('dd MMM y').format(parsedUpdated)
        : '09 Dec 2026';

    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        leadingWidth: 68,
        leading: Center(
          child: Padding(
            padding: const EdgeInsets.only(left: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: borderColor),
                  boxShadow: isDark
                      ? null
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                ),
                child: const Icon(Icons.arrow_back_rounded, size: 19),
              ),
            ),
          ),
        ),
        title: Text(
          'Health Profile',
          style: textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Your health, at a glance.',
                    style: textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Keep your health information organized and up to date in one place.',
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? const [Color(0xFF0A6C63), Color(0xFF073E3B)]
                            : const [Color(0xFF0A8577), Color(0xFF065F5B)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: const Text(
                                      'Self-reported information',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  const Text(
                                    'My Health Profile',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    patient.fullName,
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(
                                LucideIcons.activity,
                                color: Colors.white,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                'Last updated: $updatedLabel',
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11.5,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              style: TextButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: const Color(0xFF065F5B),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () =>
                                  _openEditHealthProfile('basic'),
                              child: const Text(
                                'Edit Profile',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(
                    'Basic Health Information',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _HealthMetricTile(
                          icon: Icons.bloodtype_outlined,
                          iconBg: isDark
                              ? const Color(0xFF3A181B)
                              : const Color(0xFFFEE2E2),
                          iconColor: AppColors.error,
                          label: 'Blood Group',
                          value: patient.bloodGroup.isEmpty
                              ? 'Not set'
                              : patient.bloodGroup,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _HealthMetricTile(
                          icon: Icons.straighten_rounded,
                          iconBg: isDark
                              ? const Color(0xFF102A43)
                              : const Color(0xFFE0F2FE),
                          iconColor: AppColors.info,
                          label: 'Height',
                          value: _data.heightCm != null
                              ? '${_data.heightCm!.toStringAsFixed(0)} cm'
                              : 'Not set',
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _HealthMetricTile(
                          icon: Icons.monitor_weight_outlined,
                          iconBg: isDark
                              ? const Color(0xFF2E1E4A)
                              : const Color(0xFFF3E8FF),
                          iconColor: const Color(0xFF7C3AED),
                          label: 'Weight',
                          value: _data.weightKg != null
                              ? '${_data.weightKg!.toStringAsFixed(1)} kg'
                              : 'Not set',
                          caption: shortUpdated,
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _HealthMetricTile(
                          icon: Icons.accessibility_new_rounded,
                          iconBg: isDark
                              ? const Color(0xFF0E3E3A)
                              : const Color(0xFFD6F5EE),
                          iconColor: primaryColor,
                          label: 'BMI',
                          value: _data.bmi != null
                              ? '${_data.bmi!.toStringAsFixed(1)} kg/m²'
                              : '--',
                          caption: 'Informational',
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  _SectionHeaderRow(
                    title: 'Allergies',
                    actionLabel: patient.allergies.isEmpty &&
                            !_data.noKnownAllergiesConfirmed
                        ? 'Add Information'
                        : 'Edit Allergies',
                    primaryColor: primaryColor,
                    onTap: () => _openEditHealthProfile('allergies'),
                  ),
                  const SizedBox(height: 10),
                  if (patient.allergies.isEmpty &&
                      _data.noKnownAllergiesConfirmed)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFD6F5EE),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              LucideIcons.circleCheck,
                              size: 20,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'No known allergies reported',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Confirmed by patient · $shortUpdated',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else if (patient.allergies.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.darkSurfaceAlt
                                  : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.help_outline_rounded,
                              size: 20,
                              color: subtleText,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Allergy information not provided',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Add allergies or mark "No known allergies" when ready.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final allergy in patient.allergies) ...[
                      Builder(
                        builder: (_) {
                          final meta = _data.allergyMeta[allergy] ??
                              _data.allergyMeta.entries
                                  .where(
                                    (e) =>
                                        e.key.toLowerCase() ==
                                        allergy.toLowerCase(),
                                  )
                                  .firstOrNull
                                  ?.value;
                          final category = meta?.category ?? 'Environmental';
                          final severity = meta?.severity ?? 'Mild';
                          final isSevere = severity.toLowerCase() == 'severe';
                          final notes = meta?.notes ?? '';
                          final severityColor = isSevere
                              ? Colors.white
                              : (severity == 'Moderate'
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFFB45309));
                          final categoryIcon = switch (category) {
                            'Food' => LucideIcons.nut,
                            'Medication' => LucideIcons.pill,
                            'Environmental' => LucideIcons.wind,
                            _ => LucideIcons.alertCircle,
                          };
                          final cardBg = isSevere
                              ? (isDark
                                  ? const Color(0xFF3A181B)
                                  : const Color(0xFFFEF2F2))
                              : (isDark
                                  ? const Color(0xFF2B2412)
                                  : const Color(0xFFFFFCEB));
                          final cardBorder = isSevere
                              ? (isDark
                                  ? const Color(0xFF7F1D1D)
                                  : const Color(0xFFFCA5A5))
                              : (isDark
                                  ? const Color(0xFF5A481B)
                                  : const Color(0xFFFDE68A));
                          final iconBoxBg = isSevere
                              ? (isDark
                                  ? const Color(0xFF4B1D20)
                                  : Colors.white)
                              : (isDark
                                  ? const Color(0xFF3E3216)
                                  : Colors.white);
                          final iconBoxBorder = isSevere
                              ? (isDark
                                  ? const Color(0xFF991B1B)
                                  : const Color(0xFFFCA5A5))
                              : (isDark
                                  ? const Color(0xFF6B531F)
                                  : const Color(0xFFFCE29C));
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cardBg,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: cardBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: iconBoxBg,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: iconBoxBorder),
                                  ),
                                  child: Icon(
                                    isSevere
                                        ? Icons.warning_amber_rounded
                                        : categoryIcon,
                                    size: 20,
                                    color: isSevere
                                        ? (isDark
                                            ? AppColors.error
                                            : const Color(0xFFB91C1C))
                                        : const Color(0xFFB45309),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Expanded(
                                            child: Text(
                                              allergy,
                                              style: textTheme.titleSmall
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: isSevere
                                                  ? const Color(0xFFB91C1C)
                                                  : (isDark
                                                      ? const Color(0xFF3E3216)
                                                      : Colors.white),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                              border: isSevere
                                                  ? null
                                                  : Border.all(
                                                      color: isDark
                                                          ? const Color(
                                                              0xFF6B531F,
                                                            )
                                                          : const Color(
                                                              0xFFFCE29C,
                                                            ),
                                                    ),
                                            ),
                                            child: Text(
                                              isSevere ? '! Severe' : severity,
                                              style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w700,
                                                color: severityColor,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Category: $category',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: subtleText,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isSevere
                                            ? 'Reported reaction: ${meta?.reaction ?? 'Severe reaction'}'
                                            : 'Reaction: ${meta?.reaction ?? 'Mild sensitivity'}',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: subtleText,
                                          fontSize: 12,
                                        ),
                                      ),
                                      if (isSevere) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          'Self-reported severity',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                      if (notes.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          'Notes: $notes',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  const SizedBox(height: 14),
                  _SectionHeaderRow(
                    title: 'Medical Conditions',
                    actionLabel: 'Edit Conditions',
                    primaryColor: primaryColor,
                    onTap: () => _openEditHealthProfile('conditions'),
                  ),
                  const SizedBox(height: 10),
                  if (_data.conditions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFD6F5EE),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              LucideIcons.circleCheck,
                              size: 20,
                              color: primaryColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'No medical conditions reported',
                                  style: textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  'Indicated by patient · Self-reported',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < _data.conditions.length; i++) ...[
                            if (i > 0)
                              Divider(height: 1, color: borderColor),
                            Builder(
                              builder: (_) {
                                final cond = _data.conditions[i];
                                final isOngoing =
                                    cond.status.toLowerCase() == 'ongoing';
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 14,
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  cond.name,
                                                  style: textTheme.bodyMedium
                                                      ?.copyWith(
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 3),
                                                Text(
                                                  'Reported since: ${cond.reportedSince}',
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                    color: subtleText,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.end,
                                            children: [
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 12,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isOngoing
                                                      ? (isDark
                                                          ? const Color(
                                                              0xFF0E3E3A,
                                                            )
                                                          : const Color(
                                                              0xFFCCFBF1,
                                                            ))
                                                      : (isDark
                                                          ? AppColors
                                                              .darkSurfaceAlt
                                                          : const Color(
                                                              0xFFF1F5F9,
                                                            )),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                                child: Text(
                                                  cond.status,
                                                  style: TextStyle(
                                                    fontSize: 11,
                                                    fontWeight: FontWeight.w700,
                                                    color: isOngoing
                                                        ? primaryColor
                                                        : subtleText,
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 10,
                                                  vertical: 3,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isDark
                                                      ? AppColors.darkSurfaceAlt
                                                      : const Color(0xFFF8FAFC),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                  border: Border.all(
                                                    color: borderColor,
                                                  ),
                                                ),
                                                child: Text(
                                                  'Self-reported',
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color: subtleText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      if (cond.notes.isNotEmpty) ...[
                                        const SizedBox(height: 8),
                                        Text(
                                          'Notes: ${cond.notes}',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: subtleText,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  Text(
                    'Current Medications',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFD6F5EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                LucideIcons.pill,
                                size: 20,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Medications &\nReminders',
                                          style:
                                              textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            height: 1.25,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppColors.darkSurfaceAlt
                                              : const Color(0xFFF1F5F9),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Coming Soon',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: subtleText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Your active medication list will appear here once the Medications & Reminders module is available.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryColor,
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (GoRouter.maybeOf(context) != null) {
                              context.push('/medications');
                            }
                          },
                          child: const Text(
                            'View All Medications',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SectionHeaderRow(
                    title: 'Surgical History',
                    actionLabel: 'Edit Surgical History',
                    primaryColor: primaryColor,
                    onTap: () => _openEditHealthProfile('surgeries'),
                  ),
                  const SizedBox(height: 10),
                  if (_data.surgeries.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        'No surgeries recorded.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < _data.surgeries.length; i++)
                            Builder(
                              builder: (_) {
                                final s = _data.surgeries[i];
                                final isFirst = i == 0;
                                final isLast = i == _data.surgeries.length - 1;
                                return IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      SizedBox(
                                        width: 20,
                                        child: Column(
                                          children: [
                                            const SizedBox(height: 5),
                                            Container(
                                              width: 9,
                                              height: 9,
                                              decoration: BoxDecoration(
                                                color: isFirst
                                                    ? primaryColor
                                                    : (isDark
                                                        ? AppColors.darkBorder
                                                        : const Color(
                                                            0xFFD1D5DB,
                                                          )),
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                            if (!isLast)
                                              Expanded(
                                                child: Container(
                                                  width: 1.5,
                                                  margin: const EdgeInsets
                                                      .symmetric(
                                                    vertical: 4,
                                                  ),
                                                  color: borderColor,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Padding(
                                          padding: EdgeInsets.only(
                                            bottom: isLast ? 0 : 16,
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      s.name,
                                                      style: textTheme
                                                          .bodyMedium
                                                          ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w700,
                                                      ),
                                                    ),
                                                  ),
                                                  if (isFirst) ...[
                                                    const SizedBox(width: 8),
                                                    Container(
                                                      padding: const EdgeInsets
                                                          .symmetric(
                                                        horizontal: 10,
                                                        vertical: 3,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isDark
                                                            ? AppColors
                                                                .darkSurfaceAlt
                                                            : const Color(
                                                                0xFFF1F5F9,
                                                              ),
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(999),
                                                      ),
                                                      child: Text(
                                                        'Patient-reported',
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color: subtleText,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                isFirst
                                                    ? 'Year: ${s.year}'
                                                    : 'Year: ${s.year} · Patient-reported',
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: isFirst
                                                      ? primaryColor
                                                      : subtleText,
                                                  fontWeight: isFirst
                                                      ? FontWeight.w600
                                                      : FontWeight.w400,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              if (s.hospital.isNotEmpty) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  'Facility: ${s.hospital}',
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                    color: subtleText,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                              if (s.notes.isNotEmpty) ...[
                                                const SizedBox(height: 3),
                                                Text(
                                                  'Notes: ${s.notes}',
                                                  style: textTheme.bodySmall
                                                      ?.copyWith(
                                                    color: subtleText,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  _SectionHeaderRow(
                    title: 'Family Medical History',
                    actionLabel: 'Edit Family History',
                    primaryColor: primaryColor,
                    onTap: () => _openEditHealthProfile('family'),
                  ),
                  const SizedBox(height: 10),
                  if (_data.familyHistory.isEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor),
                      ),
                      child: Text(
                        'No family medical history recorded.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                    )
                  else
                    Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: BoxDecoration(
                        color: surfaceColor,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: borderColor),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < _data.familyHistory.length; i++) ...[
                            if (i > 0)
                              Divider(height: 1, color: borderColor),
                            Builder(
                              builder: (_) {
                                final f = _data.familyHistory[i];
                                return Padding(
                                  padding: const EdgeInsets.all(14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? const Color(0xFF0E3E3A)
                                              : const Color(0xFFD6F5EE),
                                          borderRadius:
                                              BorderRadius.circular(11),
                                        ),
                                        child: Icon(
                                          LucideIcons.users,
                                          size: 18,
                                          color: primaryColor,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.center,
                                              children: [
                                                Expanded(
                                                  child: Text(
                                                    f.condition,
                                                    style: textTheme.bodyMedium
                                                        ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 3,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: isDark
                                                        ? AppColors
                                                            .darkSurfaceAlt
                                                        : const Color(
                                                            0xFFF1F5F9,
                                                          ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      999,
                                                    ),
                                                  ),
                                                  child: Text(
                                                    f.relationCategory,
                                                    style: TextStyle(
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: subtleText,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              'Relationship: ${f.relationDisplay}',
                                              style:
                                                  textTheme.bodySmall?.copyWith(
                                                color: subtleText,
                                                fontSize: 12,
                                              ),
                                            ),
                                            if (f.notes.isNotEmpty) ...[
                                              const SizedBox(height: 4),
                                              Text(
                                                'Notes: ${f.notes}',
                                                style: textTheme.bodySmall
                                                    ?.copyWith(
                                                  color: subtleText,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Family Members',
                              style: textTheme.labelLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            TextButton.icon(
                              key: const Key('addFamilyMemberButton'),
                              onPressed: _openAddFamilyMemberDialog,
                              icon: const Icon(
                                Icons.person_add_outlined,
                                size: 17,
                              ),
                              label: const Text('Add'),
                            ),
                          ],
                        ),
                        if (patient.familyMembers.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Text(
                              'No family members added yet.',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                              ),
                            ),
                          )
                        else
                          for (final m in patient.familyMembers)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              dense: true,
                              leading: CircleAvatar(
                                radius: 18,
                                backgroundColor: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : AppColors.primaryContainer,
                                child: Icon(
                                  Icons.family_restroom_rounded,
                                  size: 17,
                                  color: primaryColor,
                                ),
                              ),
                              title: Text(
                                m.fullName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                '${m.relationship} • Blood ${m.bloodGroup}',
                              ),
                              trailing: IconButton(
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 19,
                                ),
                                onPressed: () => ref
                                    .read(authControllerProvider.notifier)
                                    .removeFamilyMember(m.id),
                              ),
                            ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  _SectionHeaderRow(
                    title: 'Lifestyle Information',
                    actionLabel: 'Edit Lifestyle Information',
                    primaryColor: primaryColor,
                    onTap: () => _openEditHealthProfile('lifestyle'),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      children: [
                        for (final row in [
                          (
                            Icons.directions_run_rounded,
                            'Physical Activity',
                            _data.physicalActivity,
                          ),
                          (
                            Icons.smoke_free_rounded,
                            'Smoking Status',
                            _data.smokingStatus,
                          ),
                          (
                            Icons.local_bar_outlined,
                            'Alcohol Consumption',
                            _data.alcoholConsumption,
                          ),
                          (
                            Icons.restaurant_outlined,
                            'Dietary Preference',
                            _data.dietaryPreference,
                          ),
                          (
                            LucideIcons.moon,
                            'Average Sleep Duration',
                            _data.averageSleep,
                          ),
                        ]) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 32,
                                  height: 32,
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0E3E3A)
                                        : const Color(0xFFD6F5EE),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    row.$1,
                                    size: 16,
                                    color: primaryColor,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Text(
                                  row.$2,
                                  maxLines: 1,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    row.$3,
                                    textAlign: TextAlign.end,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (row.$2 != 'Average Sleep Duration')
                            Divider(
                              height: 1,
                              indent: 58,
                              color: borderColor.withValues(alpha: 0.7),
                            ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD8F6EF),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF134E4A)
                            : const Color(0xFF99F6E4),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                LucideIcons.trendingUp,
                                size: 20,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Track your health measurements',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'View and manage your recorded health measurements over time.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final metric in const [
                              'Heart rate',
                              'Blood pressure',
                              'Weight',
                              'Blood oxygen',
                              'Temperature',
                              'Blood glucose',
                            ])
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.darkSurface
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: isDark
                                        ? AppColors.darkBorder
                                        : const Color(0xFFA7F3D0),
                                  ),
                                ),
                                child: Text(
                                  metric,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            if (GoRouter.maybeOf(context) != null) {
                              context.push('/health-overview');
                            }
                          },
                          child: const Text(
                            'View Health Overview',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFD6F5EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                LucideIcons.phoneCall,
                                size: 19,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Emergency Contacts',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$_emergencyCount ${_emergencyCount == 1 ? 'saved contact' : 'saved contacts'}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Keep trusted contacts organized for your personal reference. Contacts are not notified automatically.',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryColor,
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () async {
                            await showEmergencyContactsSheet(
                              context,
                              userId: patient.id,
                            );
                            await _refreshEmergencyCount(patient.id);
                          },
                          child: const Text(
                            'Manage Contacts',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFD6F5EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                LucideIcons.fileText,
                                size: 19,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Medical Records',
                                          style: textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isDark
                                              ? AppColors.darkSurfaceAlt
                                              : const Color(0xFFF1F5F9),
                                          borderRadius:
                                              BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          'Coming Soon',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w600,
                                            color: subtleText,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    'Access your uploaded medical documents.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryColor,
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (GoRouter.maybeOf(context) != null) {
                              context.go('/records');
                            }
                          },
                          child: const Text(
                            'View Medical Records',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: surfaceColor,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: borderColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFD6F5EE),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                LucideIcons.shieldCheck,
                                size: 19,
                                color: primaryColor,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Your health information is yours.',
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Information in your health profile is provided by you and is not independently verified by a healthcare professional.\n\nThis profile is for personal organization and does not replace professional medical advice, diagnosis or treatment.',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: subtleText,
                                      height: 1.45,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: primaryColor,
                            side: BorderSide(color: borderColor),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () {
                            if (GoRouter.maybeOf(context) != null) {
                              context.push('/privacy');
                            }
                          },
                          child: const Text(
                            'Manage Privacy',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            decoration: BoxDecoration(
              color: surfaceColor,
              border: Border(top: BorderSide(color: borderColor)),
            ),
            child: SafeArea(
              top: false,
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () => _openEditHealthProfile('basic'),
                  icon: const Icon(LucideIcons.squarePen, size: 17),
                  label: const Text(
                    'Edit Health Profile',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HealthMetricTile extends StatelessWidget {
  const _HealthMetricTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    this.caption,
    required this.surfaceColor,
    required this.borderColor,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final String? caption;
  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: iconColor),
          ),
          const SizedBox(height: 12),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(color: subtleText),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(
              caption!,
              style: textTheme.labelSmall?.copyWith(
                color: subtleText,
                fontSize: 10.5,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SectionHeaderRow extends StatelessWidget {
  const _SectionHeaderRow({
    required this.title,
    required this.actionLabel,
    required this.primaryColor,
    required this.onTap,
  });

  final String title;
  final String actionLabel;
  final Color primaryColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        TextButton(
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: onTap,
          child: Text(
            actionLabel,
            style: TextStyle(
              fontSize: 12.5,
              color: primaryColor,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
