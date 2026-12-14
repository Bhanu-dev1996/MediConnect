import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/core/widgets/healora_phone_field.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_data.dart';
import 'package:mediconnect/features/profile/presentation/emergency_contacts_sheets.dart';

enum EmergencyContactFormOutcome { saved, updated, removed }

class AddEditEmergencyContactScreen extends ConsumerStatefulWidget {
  const AddEditEmergencyContactScreen({
    super.key,
    required this.userId,
    this.existingContact,
  });

  final String userId;
  final EmergencyContactItem? existingContact;

  @override
  ConsumerState<AddEditEmergencyContactScreen> createState() =>
      _AddEditEmergencyContactScreenState();
}

class _AddEditEmergencyContactScreenState
    extends ConsumerState<AddEditEmergencyContactScreen> {
  final _nameCtrl = TextEditingController();
  final _customRelCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _altPhoneCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  bool _loading = true;
  bool _isSaving = false;
  bool _showAdditional = false;
  bool _permissionChecked = false;
  bool _isPrimary = false;
  String? _saveError;

  String _relationship = '';

  List<EmergencyContactItem> _allContacts = const [];

  // Validation error flags (shown after submit attempt or blur)
  bool _submitted = false;
  String? _nameError;
  String? _relError;
  String? _customRelError;
  String? _phoneError;
  String? _altPhoneError;
  String? _permissionError;

  // Snapshot for dirty check
  String _origName = '';
  String _origRel = '';
  String _origCustomRel = '';
  String _origPhone = '';
  String _origAltPhone = '';
  String _origEmail = '';
  String _origNotes = '';
  bool _origPrimary = false;

  bool get _isEditing => widget.existingContact != null;

  @override
  void initState() {
    super.initState();
    _nameCtrl.addListener(_onFieldChanged);
    _customRelCtrl.addListener(_onFieldChanged);
    _phoneCtrl.addListener(_onFieldChanged);
    _altPhoneCtrl.addListener(_onFieldChanged);
    _emailCtrl.addListener(_onFieldChanged);
    _notesCtrl.addListener(_onFieldChanged);
    _initStateData();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _customRelCtrl.dispose();
    _phoneCtrl.dispose();
    _altPhoneCtrl.dispose();
    _emailCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _onFieldChanged() {
    if (_submitted) _runValidation();
    if (mounted) setState(() {});
  }

  Future<void> _initStateData() async {
    var list = await EmergencyContactItem.loadForUser(widget.userId);
    if (!kUseMockData) {
      try {
        list =
            await ref.read(phase3ApiServiceProvider).fetchEmergencyContacts();
        await EmergencyContactItem.saveForUser(widget.userId, list);
      } catch (_) {}
    }
    if (!mounted) return;
    _allContacts = list;

    final existing = widget.existingContact;
    if (existing != null) {
      _nameCtrl.text = existing.name;
      if (kEmergencyRelationships.contains(existing.relationship)) {
        _relationship = existing.relationship;
      } else if (existing.relationship.trim().isNotEmpty) {
        _relationship = 'Other';
        _customRelCtrl.text = existing.relationship;
      }
      _phoneCtrl.text = stripIndiaDialCode(existing.phone);
      _altPhoneCtrl.text = stripIndiaDialCode(existing.alternatePhone);

      _emailCtrl.text = existing.email;
      _notesCtrl.text = existing.notes;
      _isPrimary = existing.isPrimary;
      _permissionChecked = true;
      _showAdditional = existing.email.isNotEmpty || existing.notes.isNotEmpty;

      _origName = _nameCtrl.text;
      _origRel = _relationship;
      _origCustomRel = _customRelCtrl.text;
      _origPhone = _phoneCtrl.text;
      _origAltPhone = _altPhoneCtrl.text;
      _origEmail = _emailCtrl.text;
      _origNotes = _notesCtrl.text;
      _origPrimary = _isPrimary;
    }

    setState(() => _loading = false);
  }

  bool get _hasChanges {
    return _nameCtrl.text != _origName ||
        _relationship != _origRel ||
        _customRelCtrl.text != _origCustomRel ||
        _phoneCtrl.text != _origPhone ||
        _altPhoneCtrl.text != _origAltPhone ||
        _emailCtrl.text != _origEmail ||
        _notesCtrl.text != _origNotes ||
        _isPrimary != _origPrimary;
  }

  String _normalizeDigits(String raw) => raw.replaceAll(RegExp(r'\D'), '');

  String get _formattedPrimaryPhone => formatIndiaPhone(_phoneCtrl.text);

  String get _formattedAltPhone => formatIndiaPhone(_altPhoneCtrl.text);

  bool get _isDuplicatePhone {
    final digits = _normalizeDigits(_formattedPrimaryPhone);
    if (digits.length < 7) return false;
    for (final c in _allContacts) {
      if (_isEditing && c.id == widget.existingContact!.id) continue;
      if (_normalizeDigits(c.phone) == digits) return true;
    }
    return false;
  }

  bool _runValidation() {
    final name = _nameCtrl.text.trim();
    final primaryDigits = _normalizeDigits(_phoneCtrl.text);
    final altDigits = _normalizeDigits(_altPhoneCtrl.text);

    _nameError = name.isEmpty ? "Enter the contact's full name." : null;
    _relError = _relationship.isEmpty ? 'Select a relationship.' : null;
    _customRelError =
        (_relationship == 'Other' && _customRelCtrl.text.trim().isEmpty)
            ? 'Specify relationship.'
            : null;

    if (primaryDigits.length < 7) {
      _phoneError = 'Enter a valid phone number.';
    } else if (_isDuplicatePhone) {
      _phoneError =
          'This phone number is already saved in your emergency contacts.';
    } else {
      _phoneError = null;
    }

    if (_altPhoneCtrl.text.trim().isNotEmpty) {
      if (altDigits.length < 7) {
        _altPhoneError = 'Enter a valid alternative phone number.';
      } else if (_normalizeDigits(_formattedAltPhone) ==
          _normalizeDigits(_formattedPrimaryPhone)) {
        _altPhoneError = 'Alternative number cannot match the primary number.';
      } else {
        _altPhoneError = null;
      }
    } else {
      _altPhoneError = null;
    }

    _permissionError =
        (!_isEditing && !_permissionChecked)
            ? 'Confirm you have permission before saving.'
            : null;

    return _nameError == null &&
        _relError == null &&
        _customRelError == null &&
        _phoneError == null &&
        _altPhoneError == null &&
        _permissionError == null;
  }

  String get _liveInitials {
    return EmergencyContactItem(
      id: '',
      name: _nameCtrl.text,
      relationship: '',
      phone: '',
    ).initials;
  }

  Future<void> _handleCancel() async {
    if (!_hasChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final discard = await showDiscardContactChangesSheet(context);
    if (discard && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _togglePrimary(bool value) async {
    if (value == _isPrimary) return;
    if (value) {
      final existingPrimary = _allContacts
          .where((c) => c.isPrimary && c.id != widget.existingContact?.id)
          .firstOrNull;
      if (existingPrimary != null) {
        final confirmed = await showReplacePrimaryContactSheet(
          context,
          existingPrimary: existingPrimary,
          newName: _nameCtrl.text,
          newRelationship: _relationship == 'Other'
              ? (_customRelCtrl.text.trim().isEmpty
                  ? 'Other'
                  : _customRelCtrl.text.trim())
              : (_relationship.isEmpty ? 'Emergency Contact' : _relationship),
        );
        if (!confirmed || !mounted) return;
      }
    } else if (_isEditing && widget.existingContact?.isPrimary == true) {
      final confirmed = await showClearPrimaryConfirmSheet(context);
      if (!confirmed || !mounted) return;
    }
    setState(() => _isPrimary = value);
  }

  Future<void> _saveContact() async {
    _submitted = true;
    final ok = _runValidation();
    if (!ok) {
      setState(() {});
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final resolvedRel = _relationship == 'Other'
          ? _customRelCtrl.text.trim()
          : _relationship;

      final updatedItem = EmergencyContactItem(
        id: widget.existingContact?.id ??
            'ec-${DateTime.now().millisecondsSinceEpoch}',
        name: _nameCtrl.text.trim(),
        relationship: resolvedRel,
        phone: _formattedPrimaryPhone,
        alternatePhone: _formattedAltPhone,
        email: _emailCtrl.text.trim(),
        notes: _notesCtrl.text.trim(),
        isPrimary: _isPrimary,
      );

      var savedItem = updatedItem;
      if (!kUseMockData) {
        savedItem = _isEditing
            ? await ref
                .read(phase3ApiServiceProvider)
                .updateEmergencyContact(updatedItem)
            : await ref
                .read(phase3ApiServiceProvider)
                .createEmergencyContact(updatedItem);
      }

      final List<EmergencyContactItem> nextList;
      if (_isEditing) {
        nextList = [
          for (final c in _allContacts)
            if (c.id == savedItem.id)
              savedItem
            else
              savedItem.isPrimary ? c.copyWith(isPrimary: false) : c,
        ];
      } else {
        nextList = [
          for (final c in _allContacts)
            savedItem.isPrimary ? c.copyWith(isPrimary: false) : c,
          savedItem,
        ];
      }

      await EmergencyContactItem.saveForUser(widget.userId, nextList);
      if (!mounted) return;
      Navigator.of(context).pop(
        _isEditing
            ? EmergencyContactFormOutcome.updated
            : EmergencyContactFormOutcome.saved,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveError =
              "We couldn't save your emergency contact. Please try again. Your entered details have been preserved.";
        });
      }
    }
  }

  Future<void> _removeContact() async {
    final existing = widget.existingContact;
    if (existing == null) return;
    final confirmed = await showRemoveContactConfirmSheet(
      context,
      contact: existing,
    );
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref
            .read(phase3ApiServiceProvider)
            .deleteEmergencyContact(existing.id);
      } catch (_) {
        if (mounted) {
          setState(() {
            _saveError =
                "We couldn't remove this emergency contact right now. Please try again.";
          });
        }
        return;
      }
    }
    final nextList = _allContacts.where((c) => c.id != existing.id).toList();
    await EmergencyContactItem.saveForUser(widget.userId, nextList);
    if (mounted) {
      Navigator.of(context).pop(EmergencyContactFormOutcome.removed);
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

    final appBar = AppBar(
      centerTitle: true,
      leadingWidth: 68,
      leading: Center(
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: _handleCancel,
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
        _isEditing ? 'Edit Emergency Contact' : 'Add Emergency Contact',
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

    if (_loading) {
      return Scaffold(
        appBar: appBar,
        body: const _AddEditContactSkeleton(),
      );
    }

    if (!_isEditing && _allContacts.length >= kMaxEmergencyContacts) {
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
                          ? const Color(0xFF3E3216)
                          : const Color(0xFFFEF3C7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.group_off_outlined,
                      color: Color(0xFFD97706),
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Maximum contacts reached',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'You have already saved the maximum of $kMaxEmergencyContacts emergency contacts. Remove an existing contact before adding a new one.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Manage Contacts'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final avatarWidget = Column(
      children: [
        CircleAvatar(
          radius: 34,
          backgroundColor:
              isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
          child: _nameCtrl.text.trim().isEmpty
              ? Icon(Icons.person_outline_rounded, size: 30, color: primaryColor)
              : Text(
                  _liveInitials,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: primaryColor,
                  ),
                ),
        ),
        const SizedBox(height: 6),
        Text(
          _isEditing && _relationship.isNotEmpty
              ? _relationship
              : 'Initials generated automatically from Full Name.',
          style: textTheme.bodySmall?.copyWith(
            color: subtleText,
            fontSize: 11,
          ),
        ),
      ],
    );

    final contactInfoCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Contact Information',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'Enter the details of the person you trust.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Text(
            'Full Name *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _nameCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Enter full name',
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
              errorText: _nameError,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Relationship *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () async {
              final chosen = await showRelationshipPickerSheet(
                context,
                current: _relationship,
              );
              if (chosen != null && mounted) {
                setState(() {
                  _relationship = chosen;
                  _relError = null;
                });
              }
            },
            child: InputDecorator(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.people_outline_rounded, size: 18),
                suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
                errorText: _relError,
              ),
              child: Text(
                _relationship.isEmpty ? 'Select relationship' : _relationship,
                style: TextStyle(
                  color: _relationship.isEmpty ? subtleText : null,
                  fontWeight:
                      _relationship.isEmpty ? FontWeight.w400 : FontWeight.w600,
                ),
              ),
            ),
          ),
          if (_relationship == 'Other') ...[
            const SizedBox(height: 14),
            Text(
              'Specify Relationship *',
              style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _customRelCtrl,
              maxLength: 40,
              decoration: InputDecoration(
                hintText: 'e.g. Trusted Neighbor',
                errorText: _customRelError,
              ),
            ),
          ],
        ],
      ),
    );

    final phoneInfoCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Phone Information',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            'Provide a number where this person can be reached.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Text(
            'Phone Number *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          HealoraPhoneField(
            controller: _phoneCtrl,
            errorText: _phoneError,
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Alternative Phone Number (Optional)',
                style:
                    textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (_altPhoneCtrl.text.isNotEmpty)
                InkWell(
                  onTap: () => _altPhoneCtrl.clear(),
                  child: Text(
                    'Clear',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: primaryColor,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          HealoraPhoneField(
            controller: _altPhoneCtrl,
            errorText: _altPhoneError,
          ),
        ],
      ),
    );

    final additionalInfoCard = Container(
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => setState(() => _showAdditional = !_showAdditional),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Additional Information',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Add more details if needed (Optional)',
                          style: textTheme.bodySmall?.copyWith(
                            color: subtleText,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _showAdditional
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: subtleText,
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeInOut,
            child: _showAdditional
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(height: 1, color: borderColor),
                        const SizedBox(height: 14),
                        Text(
                          'Email Address (Optional)',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _emailCtrl,
                          keyboardType: TextInputType.emailAddress,
                          decoration: const InputDecoration(
                            hintText: 'contact@example.com',
                            prefixIcon:
                                Icon(Icons.mail_outline_rounded, size: 18),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Notes (Optional)',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _notesCtrl,
                          maxLines: 3,
                          maxLength: 100,
                          decoration: const InputDecoration(
                            hintText:
                                'Availability or helpful context for contacting them...',
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );

    final primarySwitchCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isPrimary ? primaryColor : borderColor,
          width: _isPrimary ? 1.4 : 1,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD8F6EF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.star_outline_rounded,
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
                      'Set as Primary Contact',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      _isPrimary
                          ? 'Currently your preferred emergency contact'
                          : 'Make this your preferred emergency contact',
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              AppSwitch(
                value: _isPrimary,
                onChanged: _togglePrimary,
              ),
            ],
          ),
          if (_isPrimary) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3E3A)
                    : const Color(0xFFD8F6EF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 16, color: primaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This person will appear at the top of your Emergency Contacts list as your preferred contact.',
                      style: textTheme.bodySmall?.copyWith(
                        color: primaryColor,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );

    final permissionBox = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark
                  ? const Color(0xFF134E4A)
                  : const Color(0xFF99F6E4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(LucideIcons.shieldCheck, size: 18, color: primaryColor),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Respect their privacy.',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "Make sure you have permission to save this person's contact information. Healora does not automatically call, message or share your health information with emergency contacts.",
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (!_isEditing) ...[
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() {
              _permissionChecked = !_permissionChecked;
              if (_permissionChecked) _permissionError = null;
            }),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _permissionChecked
                    ? (isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFD8F6EF))
                    : surfaceColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: _permissionError != null
                      ? AppColors.error
                      : (_permissionChecked ? primaryColor : borderColor),
                  width: _permissionError != null || _permissionChecked
                      ? 1.4
                      : 1,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    _permissionChecked
                        ? LucideIcons.circleCheck
                        : Icons.radio_button_unchecked_rounded,
                    color: _permissionChecked ? primaryColor : subtleText,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "I have permission to save this person's contact information.",
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_permissionError != null) ...[
            const SizedBox(height: 4),
            Text(
              _permissionError!,
              style: const TextStyle(color: AppColors.error, fontSize: 11.5),
            ),
          ],
          const SizedBox(height: 10),
          Text(
            'Healora is not an emergency response service. Saving an emergency contact does not activate emergency monitoring or automatic assistance.',
            textAlign: TextAlign.center,
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              fontSize: 11,
            ),
          ),
        ],
      ],
    );

    final bottomBar = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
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
                onPressed: _isSaving ? null : _saveContact,
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(
                  _isSaving
                      ? 'Saving Contact...'
                      : (_saveError != null
                          ? 'Retry Save'
                          : (_isEditing ? 'Save Changes' : 'Save Contact')),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: _isSaving ? null : _handleCancel,
              child: Text(
                'Cancel',
                style: TextStyle(color: subtleText, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: appBar,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 760;

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (_saveError != null) ...[
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF3A181B)
                                : const Color(0xFFFEF2F2),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFFCA5A5)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "We couldn't save your emergency contact.",
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.error,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _saveError!,
                                style: textTheme.bodySmall?.copyWith(
                                  color: subtleText,
                                ),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(
                                onPressed: _isSaving ? null : _saveContact,
                                child: const Text('Retry Save'),
                              ),
                            ],
                          ),
                        ),
                      ],
                      Text(
                        _isEditing
                            ? 'Keep their details up to date.'
                            : 'Someone you can count on.',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isEditing
                            ? 'Update your emergency contact information whenever needed.'
                            : 'Add a trusted family member, friend or caregiver to your emergency contacts.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 18),
                      Center(child: avatarWidget),
                      const SizedBox(height: 18),
                      if (isWide) ...[
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: contactInfoCard),
                              const SizedBox(width: 14),
                              Expanded(child: phoneInfoCard),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        additionalInfoCard,
                        const SizedBox(height: 14),
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: primarySwitchCard),
                              const SizedBox(width: 14),
                              Expanded(child: permissionBox),
                            ],
                          ),
                        ),
                      ] else ...[
                        contactInfoCard,
                        const SizedBox(height: 14),
                        phoneInfoCard,
                        const SizedBox(height: 14),
                        additionalInfoCard,
                        const SizedBox(height: 14),
                        primarySwitchCard,
                        const SizedBox(height: 14),
                        permissionBox,
                      ],
                      if (_isEditing) ...[
                        const SizedBox(height: 14),
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.error,
                            backgroundColor: isDark
                                ? const Color(0xFF3A181B)
                                : const Color(0xFFFEF2F2),
                            side: BorderSide(
                              color: AppColors.error.withValues(alpha: 0.35),
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _isSaving ? null : _removeContact,
                          icon: const Icon(LucideIcons.trash2, size: 17),
                          label: const Text(
                            'Remove Emergency Contact',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              bottomBar,
            ],
          );
        },
      ),
    );
  }
}

class _AddEditContactSkeleton extends StatelessWidget {
  const _AddEditContactSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    final mintColor =
        isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          CircleAvatar(radius: 34, backgroundColor: mintColor),
          const SizedBox(height: 20),
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: boxColor.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(18),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 140,
            decoration: BoxDecoration(
              color: boxColor.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ],
      ),
    );
  }
}
