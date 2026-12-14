import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/add_edit_emergency_contact_screen.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_data.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_sheets.dart';

class EmergencyContactsScreen extends ConsumerStatefulWidget {
  const EmergencyContactsScreen({super.key, this.userId});

  final String? userId;

  @override
  ConsumerState<EmergencyContactsScreen> createState() =>
      _EmergencyContactsScreenState();
}

class _EmergencyContactsScreenState
    extends ConsumerState<EmergencyContactsScreen> {
  List<EmergencyContactItem> _contacts = const [];
  bool _loading = true;
  String? _loadError;
  String? _actionError;
  bool _dismissedPrimaryBanner = false;

  String get _resolvedUserId =>
      widget.userId ??
      ref.read(authControllerProvider).value?.id ??
      'guest-patient';

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      List<EmergencyContactItem> list;
      if (!kUseMockData) {
        try {
          list =
              await ref.read(phase3ApiServiceProvider).fetchEmergencyContacts();
          await EmergencyContactItem.saveForUser(_resolvedUserId, list);
        } catch (_) {
          list = await EmergencyContactItem.loadForUser(_resolvedUserId);
        }
      } else {
        list = await EmergencyContactItem.loadForUser(_resolvedUserId);
      }
      if (mounted) {
        setState(() {
          _contacts = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError =
              "We couldn't load your emergency contacts. Please try again.";
          _loading = false;
        });
      }
    }
  }

  Future<void> _persistAndShowToast(
    List<EmergencyContactItem> next,
    String toastMessage,
  ) async {
    try {
      await EmergencyContactItem.saveForUser(_resolvedUserId, next);
      final sorted = await EmergencyContactItem.loadForUser(_resolvedUserId);
      if (!mounted) return;
      setState(() {
        _contacts = sorted;
        _actionError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(toastMessage),
          action: SnackBarAction(label: 'Dismiss', onPressed: () {}),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _actionError =
              "Couldn't save your emergency contacts. Your saved list has been preserved.";
        });
      }
    }
  }

  Future<void> _openForm({EmergencyContactItem? existing}) async {
    final outcome = await Navigator.of(context).push<EmergencyContactFormOutcome>(
      MaterialPageRoute<EmergencyContactFormOutcome>(
        builder: (_) => AddEditEmergencyContactScreen(
          userId: _resolvedUserId,
          existingContact: existing,
        ),
      ),
    );
    if (outcome == null || !mounted) return;
    await _loadContacts();
    if (!mounted) return;
    final msg = switch (outcome) {
      EmergencyContactFormOutcome.saved => 'Emergency contact added successfully',
      EmergencyContactFormOutcome.updated =>
        'Emergency contact updated successfully',
      EmergencyContactFormOutcome.removed => 'Emergency contact removed',
    };
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        action: SnackBarAction(label: 'Dismiss', onPressed: () {}),
      ),
    );
  }

  Future<void> _handleAddContact() async {
    if (_contacts.length >= kMaxEmergencyContacts) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maximum contacts reached (5/5). Remove a contact before adding another.',
          ),
        ),
      );
      return;
    }
    await _openForm();
  }

  Future<void> _handleEditContact(EmergencyContactItem contact) async {
    await _openForm(existing: contact);
  }

  Future<void> _handleSetPrimary(EmergencyContactItem contact) async {
    final ok = await showSetPrimaryConfirmSheet(context, contact: contact);
    if (!ok || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref
            .read(phase3ApiServiceProvider)
            .setPrimaryEmergencyContact(contact.id);
      } catch (_) {
        if (mounted) {
          setState(() {
            _actionError =
                "Couldn't update your primary emergency contact. Please try again.";
          });
        }
        return;
      }
    }
    final next = [
      for (final c in _contacts) c.copyWith(isPrimary: c.id == contact.id),
    ];
    await _persistAndShowToast(next, 'Primary emergency contact updated');
  }

  Future<void> _handleChoosePrimary() async {
    if (_contacts.isEmpty) return;
    final chosenId = await showChoosePrimaryContactSheet(
      context,
      contacts: _contacts,
    );
    if (chosenId == null || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref
            .read(phase3ApiServiceProvider)
            .setPrimaryEmergencyContact(chosenId);
      } catch (_) {
        if (mounted) {
          setState(() {
            _actionError =
                "Couldn't update your primary emergency contact. Please try again.";
          });
        }
        return;
      }
    }
    final next = [
      for (final c in _contacts) c.copyWith(isPrimary: c.id == chosenId),
    ];
    await _persistAndShowToast(next, 'Primary emergency contact updated');
  }

  Future<void> _handleRemoveContact(EmergencyContactItem contact) async {
    final confirmed = await showRemoveContactConfirmSheet(
      context,
      contact: contact,
    );
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref
            .read(phase3ApiServiceProvider)
            .deleteEmergencyContact(contact.id);
      } catch (_) {
        if (mounted) {
          setState(() {
            _actionError =
                "Couldn't remove your emergency contact. Your saved list has been preserved.";
          });
        }
        return;
      }
    }
    final next = _contacts.where((c) => c.id != contact.id).toList();
    await _persistAndShowToast(next, 'Emergency contact removed');
  }

  Future<void> _handleContactOptions(EmergencyContactItem contact) async {
    final action = await showContactOptionsSheet(context, contact: contact);
    if (action == null || !mounted) return;
    switch (action) {
      case EmergencyContactAction.edit:
        await _handleEditContact(contact);
      case EmergencyContactAction.setPrimary:
        await _handleSetPrimary(contact);
      case EmergencyContactAction.copyPhone:
        await Clipboard.setData(ClipboardData(text: contact.phone));
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Copied ${contact.phone}')),
          );
        }
      case EmergencyContactAction.remove:
        await _handleRemoveContact(contact);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final hasPrimary = _contacts.any((c) => c.isPrimary);
    final atLimit = _contacts.length >= kMaxEmergencyContacts;

    final appBar = AppBar(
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
              ),
              child: const Icon(Icons.arrow_back_rounded, size: 19),
            ),
          ),
        ),
      ),
      title: Text(
        'Emergency Contacts',
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      actions: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _loading || atLimit ? null : _handleAddContact,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD8F6EF),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.group_add_outlined,
                  size: 19,
                  color: atLimit ? subtleText : primaryColor,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    if (_loading) {
      return Scaffold(
        appBar: appBar,
        body: const _EmergencyContactsSkeleton(),
      );
    }

    if (_loadError != null) {
      return Scaffold(
        appBar: appBar,
        body: Center(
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
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A181B)
                          : const Color(0xFFFEE2E2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.wifi_off_rounded,
                      color: AppColors.error,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Unable to load contacts.',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _loadError!,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _loadContacts,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Try Again'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Back to Profile'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final privacyCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDark ? const Color(0xFF134E4A) : const Color(0xFF99F6E4),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              LucideIcons.shieldCheck,
              size: 18,
              color: primaryColor,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Your contacts stay private.',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  "Emergency contact details are saved for your personal use and are not automatically shared or notified. Please obtain permission before saving another person's contact information.",
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                InkWell(
                  onTap: () {
                    if (GoRouter.maybeOf(context) != null) {
                      context.push('/privacy');
                    }
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Manage Privacy',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 14,
                        color: primaryColor,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final emergencyNotice = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Text(
        'Healora is not an emergency response service. If you need urgent medical assistance, contact your local emergency services directly.',
        textAlign: TextAlign.center,
        style: textTheme.bodySmall?.copyWith(
          color: subtleText,
          fontSize: 11,
          height: 1.4,
        ),
      ),
    );

    if (_contacts.isEmpty) {
      return Scaffold(
        appBar: appBar,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: surfaceColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: borderColor),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFD8F6EF),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.contact_phone_outlined,
                        size: 30,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Add someone you trust.',
                      textAlign: TextAlign.center,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Save a family member, friend, or caregiver so their contact details are easy to find.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _handleAddContact,
                        icon: const Icon(Icons.person_add_outlined, size: 18),
                        label: const Text(
                          'Add Emergency Contact',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Maybe Later',
                        style: TextStyle(color: subtleText),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              privacyCard,
              const SizedBox(height: 14),
              emergencyNotice,
            ],
          ),
        ),
      );
    }

    final heroCard = Container(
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
                    const Text(
                      'YOUR SUPPORT NETWORK',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Care starts with\nconnection.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Keep important contact details organized in one place.',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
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
                  LucideIcons.users,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Divider(height: 1, color: Colors.white.withValues(alpha: 0.2)),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Saved Contacts',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                '${_contacts.length} ${_contacts.length == 1 ? 'contact' : 'contacts'}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final bottomAddBar = Container(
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
            onPressed: atLimit ? null : _handleAddContact,
            icon: Icon(
              atLimit ? Icons.block_rounded : Icons.person_add_outlined,
              size: 18,
            ),
            label: Text(
              atLimit
                  ? 'Maximum Contacts Reached ($kMaxEmergencyContacts/$kMaxEmergencyContacts)'
                  : 'Add Emergency Contact',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      appBar: appBar,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;
          final primaryContact = _contacts.where((c) => c.isPrimary).firstOrNull;
          final otherContacts = _contacts.where((c) => !c.isPrimary).toList();

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_actionError != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF3A181B)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline_rounded,
                                size: 18,
                                color: AppColors.error,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _actionError!,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: AppColors.error,
                                  ),
                                ),
                              ),
                              TextButton(
                                onPressed: _loadContacts,
                                child: const Text('Try Again'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Text(
                        'Keep your loved ones close.',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Manage trusted people you may want to contact when you need support.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 14),
                      if (isWide)
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: heroCard),
                              const SizedBox(width: 14),
                              Expanded(child: privacyCard),
                            ],
                          ),
                        )
                      else
                        heroCard,
                      if (!hasPrimary && !_dismissedPrimaryBanner) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0E3E3A)
                                : const Color(0xFFD8F6EF),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isDark
                                  ? const Color(0xFF134E4A)
                                  : const Color(0xFF99F6E4),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.star_outline_rounded,
                                    size: 19,
                                    color: primaryColor,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Choose your primary contact.',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () => setState(
                                      () => _dismissedPrimaryBanner = true,
                                    ),
                                    child: Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: subtleText,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Select the person you would prefer to contact first when you need support.',
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: _handleChoosePrimary,
                                child: const Text(
                                  'Choose Primary Contact',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (atLimit) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF2B2412)
                                : const Color(0xFFFFFCEB),
                            borderRadius: BorderRadius.circular(16),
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
                                Icons.warning_amber_rounded,
                                size: 19,
                                color: AppColors.warningText,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Maximum contacts reached ($kMaxEmergencyContacts of $kMaxEmergencyContacts)',
                                      style: textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'You can save up to $kMaxEmergencyContacts emergency contacts. Remove an existing contact before adding a new one.',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: subtleText,
                                        fontSize: 11.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Your Contacts (${_contacts.length})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (atLimit)
                            Text(
                              '$kMaxEmergencyContacts / $kMaxEmergencyContacts Saved',
                              style: textTheme.bodySmall?.copyWith(
                                color: subtleText,
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          else
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: _handleAddContact,
                              child: Text(
                                '+ Add New',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (isWide) ...[
                        if (primaryContact != null) ...[
                          _EmergencyContactCard(
                            contact: primaryContact,
                            onCall: () => showCallContactSheet(
                              context,
                              contact: primaryContact,
                            ),
                            onEdit: () => _handleEditContact(primaryContact),
                            onMore: () => _handleContactOptions(primaryContact),
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (var i = 0; i < otherContacts.length; i += 2) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: _EmergencyContactCard(
                                  contact: otherContacts[i],
                                  onCall: () => showCallContactSheet(
                                    context,
                                    contact: otherContacts[i],
                                  ),
                                  onEdit: () =>
                                      _handleEditContact(otherContacts[i]),
                                  onMore: () =>
                                      _handleContactOptions(otherContacts[i]),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: i + 1 < otherContacts.length
                                    ? _EmergencyContactCard(
                                        contact: otherContacts[i + 1],
                                        onCall: () => showCallContactSheet(
                                          context,
                                          contact: otherContacts[i + 1],
                                        ),
                                        onEdit: () => _handleEditContact(
                                          otherContacts[i + 1],
                                        ),
                                        onMore: () => _handleContactOptions(
                                          otherContacts[i + 1],
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                        ],
                      ] else ...[
                        for (final c in _contacts) ...[
                          _EmergencyContactCard(
                            contact: c,
                            onCall: () =>
                                showCallContactSheet(context, contact: c),
                            onEdit: () => _handleEditContact(c),
                            onMore: () => _handleContactOptions(c),
                          ),
                          if (_contacts.length == 1 && !c.isPrimary) ...[
                            const SizedBox(height: 8),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: primaryColor,
                                side: BorderSide(
                                  color: primaryColor.withValues(alpha: 0.4),
                                ),
                                backgroundColor: isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFD8F6EF),
                                minimumSize: const Size(0, 44),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () => _handleSetPrimary(c),
                              icon: const Icon(
                                Icons.star_outline_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'Set as Primary Contact',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                        ],
                        const SizedBox(height: 4),
                        privacyCard,
                      ],
                      const SizedBox(height: 14),
                      emergencyNotice,
                    ],
                  ),
                ),
              ),
              bottomAddBar,
            ],
          );
        },
      ),
    );
  }
}

class _EmergencyContactCard extends StatelessWidget {
  const _EmergencyContactCard({
    required this.contact,
    required this.onCall,
    required this.onEdit,
    required this.onMore,
  });

  final EmergencyContactItem contact;
  final VoidCallback onCall;
  final VoidCallback onEdit;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: contact.isPrimary
              ? primaryColor.withValues(alpha: 0.45)
              : borderColor,
          width: contact.isPrimary ? 1.4 : 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 21,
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
                    fontSize: 13,
                    color: contact.isPrimary
                        ? primaryColor
                        : const Color(0xFF5B21B6),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            contact.name,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (contact.isPrimary) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFCCFBF1),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'Primary Contact',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: primaryColor,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contact.relationship,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      contact.phone,
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12.5,
                      ),
                    ),
                    if (contact.alternatePhone.isNotEmpty)
                      Text(
                        'Alt: ${contact.alternatePhone}',
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11.5,
                        ),
                      ),
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onMore,
                icon: Icon(Icons.more_vert_rounded, color: subtleText, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFD8F6EF),
                    foregroundColor: primaryColor,
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onCall,
                  icon: const Icon(LucideIcons.phoneCall, size: 15),
                  label: const Text(
                    'Call',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                    side: BorderSide(color: borderColor),
                    minimumSize: const Size(0, 42),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onEdit,
                  icon: const Icon(LucideIcons.pencil, size: 15),
                  label: const Text(
                    'Edit',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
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

class _EmergencyContactsSkeleton extends StatelessWidget {
  const _EmergencyContactsSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    final mintColor =
        isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 130,
            decoration: BoxDecoration(
              color: mintColor,
              borderRadius: BorderRadius.circular(20),
            ),
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < 2; i++) ...[
            Container(
              height: 120,
              decoration: BoxDecoration(
                color: boxColor.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
