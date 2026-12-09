import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/utils/date_formatters.dart';
import 'package:mediconnect/core/widgets/patient_avatar.dart';
import 'package:mediconnect/domain/models/patient.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _apptReminders = true;
  bool _medReminders = true;

  Future<void> _showEditProfileDialog(Patient patient) async {
    final nameCtrl = TextEditingController(text: patient.fullName);
    final phoneCtrl = TextEditingController(text: patient.phone);
    final bloodCtrl = TextEditingController(text: patient.bloodGroup);
    final allergiesCtrl =
        TextEditingController(text: patient.allergies.join(', '));

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Personal Details'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: bloodCtrl,
                decoration: const InputDecoration(labelText: 'Blood group'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: allergiesCtrl,
                decoration: const InputDecoration(
                  labelText: 'Allergies (comma separated)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (saved == true && mounted) {
      final allergies = allergiesCtrl.text
          .split(',')
          .map((s) => s.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      await ref.read(authControllerProvider.notifier).updateProfile(
            fullName: nameCtrl.text,
            phone: phoneCtrl.text,
            bloodGroup: bloodCtrl.text,
            allergies: allergies,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated.')),
        );
      }
    }
  }

  Future<void> _showAddFamilySheet() async {
    final nameCtrl = TextEditingController();
    final relationCtrl = TextEditingController();
    final bloodCtrl = TextEditingController(text: 'O+');

    final added = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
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
            TextField(
              controller: bloodCtrl,
              decoration: const InputDecoration(labelText: 'Blood group'),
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
    );

    if (added == true && nameCtrl.text.trim().length >= 2 && mounted) {
      await ref.read(authControllerProvider.notifier).addFamilyMember(
            FamilyMember(
              id: 'fam-${DateTime.now().millisecondsSinceEpoch}',
              fullName: nameCtrl.text.trim(),
              relationship: relationCtrl.text.trim().isEmpty
                  ? 'Dependent'
                  : relationCtrl.text.trim(),
              bloodGroup: bloodCtrl.text.trim().isEmpty
                  ? 'Unknown'
                  : bloodCtrl.text.trim(),
            ),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final themeMode = ref.watch(themeModeProvider);
    final textTheme = Theme.of(context).textTheme;

    if (patient == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      PatientAvatar(
                        radius: 26,
                        avatarUrl: patient.avatarUrl,
                        fallbackInitials:
                            patient.firstName.substring(0, 1).toUpperCase(),
                        backgroundColor: AppColors.primaryContainer,
                        foregroundColor: AppColors.primary,
                        initialsStyle: const TextStyle(
                          color: AppColors.primary,
                          fontWeight: FontWeight.w700,
                          fontSize: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              patient.fullName,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              patient.email,
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Edit Personal Details',
                        onPressed: () => _showEditProfileDialog(patient),
                        icon: const Icon(Icons.edit_outlined),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Text('Phone: ${patient.phone}'),
                  const SizedBox(height: 4),
                  Text(
                    'DOB: ${DateFormatters.shortDate(patient.dateOfBirth)} • Blood Type: ${patient.bloodGroup}',
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Allergies: ${patient.allergies.isEmpty ? 'None' : patient.allergies.join(', ')}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Family Members',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              TextButton.icon(
                key: const Key('addFamilyMemberButton'),
                onPressed: _showAddFamilySheet,
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Add'),
              ),
            ],
          ),
          Card(
            child: patient.familyMembers.isEmpty
                ? const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('No family members added yet.'),
                  )
                : Column(
                    children: [
                      for (var i = 0; i < patient.familyMembers.length; i++) ...[
                        ListTile(
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primaryContainer,
                            child: Icon(
                              Icons.family_restroom_rounded,
                              color: AppColors.primary,
                              size: 20,
                            ),
                          ),
                          title: Text(patient.familyMembers[i].fullName),
                          subtitle: Text(
                            '${patient.familyMembers[i].relationship} • Blood ${patient.familyMembers[i].bloodGroup}',
                          ),
                          trailing: IconButton(
                            tooltip: 'Remove',
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .removeFamilyMember(patient.familyMembers[i].id),
                            icon: const Icon(Icons.delete_outline, size: 20),
                          ),
                        ),
                        if (i < patient.familyMembers.length - 1)
                          const Divider(height: 1),
                      ],
                    ],
                  ),
          ),
          const SizedBox(height: 16),
          Text(
            'App & Notification Settings',
            style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  key: const Key('darkModeSwitch'),
                  title: const Text('Dark Mode'),
                  subtitle: const Text('Switch between light and dark theme'),
                  value: themeMode == ThemeMode.dark,
                  onChanged: (v) =>
                      ref.read(themeModeProvider.notifier).toggleDarkMode(v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Appointment Reminders'),
                  subtitle: const Text('Alerts 24h and 1h before visits'),
                  value: _apptReminders,
                  onChanged: (v) => setState(() => _apptReminders = v),
                ),
                const Divider(height: 1),
                SwitchListTile(
                  title: const Text('Medication Reminders'),
                  subtitle: const Text('Daily dose schedule alerts'),
                  value: _medReminders,
                  onChanged: (v) => setState(() => _medReminders = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.alarm_rounded, color: AppColors.primary),
                  title: const Text('Medications & Schedules'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/medications'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.receipt_long_outlined,
                      color: AppColors.primary),
                  title: const Text('Payments & Invoices'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/payments'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.help_outline_rounded,
                      color: AppColors.primary),
                  title: const Text('Help & Support'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/support'),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.gavel_outlined,
                      color: AppColors.primary),
                  title: const Text('Terms & Privacy'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/terms'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.error,
              side: const BorderSide(color: AppColors.error),
            ),
            onPressed: () =>
                ref.read(authControllerProvider.notifier).signOut(),
            icon: const Icon(Icons.logout_rounded),
            label: const Text('Sign Out'),
          ),
        ],
      ),
      ),
    );
  }
}
