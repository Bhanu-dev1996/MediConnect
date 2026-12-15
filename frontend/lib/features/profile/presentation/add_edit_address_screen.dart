import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/app_switch.dart';
import 'package:mediconnect/core/widgets/healora_phone_field.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/addresses_data.dart';
import 'package:mediconnect/features/profile/presentation/addresses_sheets.dart';

enum AddressFormOutcome { saved, updated, removed }

class AddEditAddressScreen extends ConsumerStatefulWidget {
  const AddEditAddressScreen({
    super.key,
    required this.userId,
    this.existingAddress,
  });

  final String userId;
  final SavedAddressItem? existingAddress;

  @override
  ConsumerState<AddEditAddressScreen> createState() =>
      _AddEditAddressScreenState();
}

class _AddEditAddressScreenState extends ConsumerState<AddEditAddressScreen> {
  final _customLabelCtrl = TextEditingController();
  final _recipientCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _houseCtrl = TextEditingController();
  final _streetCtrl = TextEditingController();
  final _areaCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _intlStateCtrl = TextEditingController();
  final _pinCtrl = TextEditingController();
  final _landmarkCtrl = TextEditingController();

  bool _loading = true;
  bool _isSaving = false;
  bool _submitted = false;
  bool _isDefault = false;
  bool _duplicatePromptShown = false;
  bool _confirmedDuplicate = false;
  String? _saveError;

  String _category = 'Home';
  String _country = 'India';
  String _indianState = '';
  List<SavedAddressItem> _allAddresses = const [];

  // Validation errors
  String? _labelError;
  String? _recipientError;
  String? _houseError;
  String? _cityError;
  String? _stateError;
  String? _pinError;
  Timer? _cityLookupDebounce;
  bool _resolvingState = false;
  bool _stateManuallyPicked = false;
  String _lastQueriedCity = '';

  // Snapshot for dirty check
  String _origCategory = 'Home';
  String _origCustomLabel = '';
  String _origRecipient = '';
  String _origPhone = '';
  String _origCountry = 'India';
  String _origHouse = '';
  String _origStreet = '';
  String _origArea = '';
  String _origCity = '';
  String _origState = '';
  String _origPin = '';
  String _origLandmark = '';
  bool _origDefault = false;

  bool get _isEditing => widget.existingAddress != null;

  @override
  void initState() {
    super.initState();
    for (final ctrl in [
      _customLabelCtrl,
      _recipientCtrl,
      _phoneCtrl,
      _houseCtrl,
      _streetCtrl,
      _areaCtrl,
      _cityCtrl,
      _intlStateCtrl,
      _pinCtrl,
      _landmarkCtrl,
    ]) {
      ctrl.addListener(_onChanged);
    }
    _cityCtrl.addListener(_onCityChangedForStateLookup);
    _pinCtrl.addListener(_onPinChangedForStateLookup);
    _initData();
  }

  @override
  void dispose() {
    _cityLookupDebounce?.cancel();
    _customLabelCtrl.dispose();
    _recipientCtrl.dispose();
    _phoneCtrl.dispose();
    _houseCtrl.dispose();
    _streetCtrl.dispose();
    _areaCtrl.dispose();
    _cityCtrl.dispose();
    _intlStateCtrl.dispose();
    _pinCtrl.dispose();
    _landmarkCtrl.dispose();
    super.dispose();
  }

  void _onChanged() {
    _confirmedDuplicate = false;
    _duplicatePromptShown = false;
    if (_submitted) _runValidation();
    if (mounted) setState(() {});
  }

  void _onCityChangedForStateLookup() {
    final city = _cityCtrl.text.trim();
    if (city == _lastQueriedCity) return;
    _stateManuallyPicked = false;
    _cityLookupDebounce?.cancel();
    if (city.length < 3) return;
    _cityLookupDebounce = Timer(const Duration(milliseconds: 500), () {
      _resolveStateFromApi(city: city);
    });
  }

  void _onPinChangedForStateLookup() {
    final pin = _pinCtrl.text.trim();
    if (pin.length != 6 || !RegExp(r'^\d{6}$').hasMatch(pin)) return;
    if (_indianState.isNotEmpty && _cityCtrl.text.trim().isNotEmpty) return;
    _cityLookupDebounce?.cancel();
    _cityLookupDebounce = Timer(const Duration(milliseconds: 350), () {
      _resolveStateFromApi(city: _cityCtrl.text.trim(), pincode: pin);
    });
  }

  Future<void> _resolveStateFromApi({
    String city = '',
    String pincode = '',
  }) async {
    final trimmedCity = city.trim();
    if (trimmedCity.isNotEmpty) {
      _lastQueriedCity = trimmedCity;
    }
    if (mounted) setState(() => _resolvingState = true);
    final result = await ref
        .read(phase3ApiServiceProvider)
        .resolveIndianCityState(city: trimmedCity, pincode: pincode);
    if (!mounted) return;
    // Ignore stale response if the user kept typing a different city.
    if (trimmedCity.isNotEmpty && _cityCtrl.text.trim() != trimmedCity) {
      setState(() => _resolvingState = false);
      return;
    }
    setState(() {
      _resolvingState = false;
      if (result.state != null &&
          result.state!.isNotEmpty &&
          !_stateManuallyPicked) {
        _indianState = result.state!;
        _stateError = null;
      }
      if (result.city != null &&
          result.city!.isNotEmpty &&
          _cityCtrl.text.trim().isEmpty) {
        _cityCtrl.text = result.city!;
        _cityError = null;
      }
      if (_submitted) _runValidation();
    });
  }

  Future<void> _initData() async {
    var list = await SavedAddressItem.loadForUser(widget.userId);
    if (!kUseMockData) {
      try {
        list = await ref.read(phase3ApiServiceProvider).fetchAddresses();
        await SavedAddressItem.saveForUser(widget.userId, list);
      } catch (_) {}
    }
    if (!mounted) return;
    _allAddresses = list;

    final existing = widget.existingAddress;
    if (existing != null) {
      _category = existing.resolvedCategory;
      if (_category == 'Other') {
        _customLabelCtrl.text = existing.label;
      }
      _recipientCtrl.text = existing.recipientName;
      _phoneCtrl.text = stripIndiaDialCode(existing.phone);
      _country = 'India';
      _houseCtrl.text = existing.addressLine;
      _streetCtrl.text = existing.streetRoad;
      _areaCtrl.text = existing.areaLocality;
      _cityCtrl.text = existing.city;
      if (_country == 'India') {
        _indianState = existing.stateName;
      } else {
        _intlStateCtrl.text = existing.stateName;
      }
      _pinCtrl.text = existing.pincode;
      _landmarkCtrl.text = existing.landmark;
      _isDefault = existing.isDefault;

      _origCategory = _category;
      _origCustomLabel = _customLabelCtrl.text;
      _origRecipient = _recipientCtrl.text;
      _origPhone = _phoneCtrl.text;
      _origCountry = _country;
      _origHouse = _houseCtrl.text;
      _origStreet = _streetCtrl.text;
      _origArea = _areaCtrl.text;
      _origCity = _cityCtrl.text;
      _origState = _currentStateValue;
      _origPin = _pinCtrl.text;
      _origLandmark = _landmarkCtrl.text;
      _origDefault = _isDefault;
    }

    setState(() => _loading = false);
  }

  String get _currentStateValue =>
      _country == 'India' ? _indianState : _intlStateCtrl.text.trim();

  String get _resolvedLabel {
    if (_category == 'Home') return 'Home';
    if (_category == 'Work') return 'Work';
    final custom = _customLabelCtrl.text.trim();
    return custom.isEmpty ? 'Other' : custom;
  }

  bool get _hasChanges {
    return _category != _origCategory ||
        _customLabelCtrl.text != _origCustomLabel ||
        _recipientCtrl.text != _origRecipient ||
        _phoneCtrl.text != _origPhone ||
        _country != _origCountry ||
        _houseCtrl.text != _origHouse ||
        _streetCtrl.text != _origStreet ||
        _areaCtrl.text != _origArea ||
        _cityCtrl.text != _origCity ||
        _currentStateValue != _origState ||
        _pinCtrl.text != _origPin ||
        _landmarkCtrl.text != _origLandmark ||
        _isDefault != _origDefault;
  }

  bool _runValidation() {
    _labelError =
        (_category == 'Other' && _customLabelCtrl.text.trim().isEmpty)
            ? 'Enter a label for this address.'
            : null;
    _recipientError = _recipientCtrl.text.trim().isEmpty
        ? 'Recipient name is required.'
        : null;
    _houseError = _houseCtrl.text.trim().isEmpty
        ? 'House, flat, or building is required.'
        : null;
    _cityError = _cityCtrl.text.trim().isEmpty ? 'City is required.' : null;
    _stateError = _currentStateValue.isEmpty
        ? (_country == 'India'
            ? 'Select a state or union territory.'
            : 'State / region is required.')
        : null;

    final pin = _pinCtrl.text.trim();
    if (pin.isEmpty) {
      _pinError = _country == 'India'
          ? 'Enter a valid 6-digit PIN code for India.'
          : 'Postal code is required.';
    } else if (_country == 'India' && !RegExp(r'^\d{6}$').hasMatch(pin)) {
      _pinError = 'Enter a valid 6-digit PIN code for India.';
    } else {
      _pinError = null;
    }

    return _labelError == null &&
        _recipientError == null &&
        _houseError == null &&
        _cityError == null &&
        _stateError == null &&
        _pinError == null;
  }

  bool get _hasPotentialDuplicate {
    final house = _houseCtrl.text.trim().toLowerCase();
    final city = _cityCtrl.text.trim().toLowerCase();
    if (house.isEmpty || city.isEmpty) return false;
    for (final a in _allAddresses) {
      if (_isEditing && a.id == widget.existingAddress!.id) continue;
      if (a.addressLine.trim().toLowerCase() == house &&
          a.city.trim().toLowerCase() == city) {
        return true;
      }
    }
    return false;
  }

  String get _previewLines {
    final parts = [
      _houseCtrl.text.trim(),
      _streetCtrl.text.trim(),
      _areaCtrl.text.trim(),
    ].where((p) => p.isNotEmpty).toList();
    final cityLine = [
      _cityCtrl.text.trim(),
      _currentStateValue,
      _pinCtrl.text.trim(),
    ].where((p) => p.isNotEmpty).join(', ');
    final lines = <String>[
      if (parts.isNotEmpty) parts.join(', '),
      if (cityLine.isNotEmpty) cityLine,
      _country,
      if (_landmarkCtrl.text.trim().isNotEmpty)
        'Landmark: ${_landmarkCtrl.text.trim()}',
    ];
    return lines.join('\n');
  }

  Future<void> _handleCancel() async {
    if (!_hasChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }
    final discard = await showDiscardAddressChangesSheet(context);
    if (discard && mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _toggleDefault(bool value) async {
    if (value == _isDefault) return;
    if (value) {
      final currentDefault = _allAddresses
          .where((a) => a.isDefault && a.id != widget.existingAddress?.id)
          .firstOrNull;
      if (currentDefault != null) {
        final confirmed = await showReplaceDefaultAddressSheet(
          context,
          currentDefault: currentDefault,
          newLabel: _resolvedLabel,
          newCategory: _category,
          newAddressSummary: [
            _houseCtrl.text.trim(),
            _streetCtrl.text.trim(),
            _cityCtrl.text.trim(),
          ].where((p) => p.isNotEmpty).join(', '),
        );
        if (!confirmed || !mounted) return;
      }
    } else if (_isEditing && widget.existingAddress?.isDefault == true) {
      final confirmed = await showClearDefaultDesignationSheet(context);
      if (!confirmed || !mounted) return;
    }
    setState(() => _isDefault = value);
  }

  Future<void> _saveAddress() async {
    _submitted = true;
    final valid = _runValidation();
    if (!valid) {
      setState(() {});
      return;
    }

    if (!_confirmedDuplicate && _hasPotentialDuplicate) {
      setState(() => _duplicatePromptShown = true);
      return;
    }

    setState(() {
      _isSaving = true;
      _saveError = null;
    });

    try {
      final updated = SavedAddressItem(
        id: widget.existingAddress?.id ??
            'addr-${DateTime.now().millisecondsSinceEpoch}',
        label: _resolvedLabel,
        category: _category,
        recipientName: _recipientCtrl.text.trim(),
        addressLine: _houseCtrl.text.trim(),
        streetRoad: _streetCtrl.text.trim(),
        areaLocality: _areaCtrl.text.trim(),
        city: _cityCtrl.text.trim(),
        stateName: _currentStateValue,
        country: _country,
        pincode: _pinCtrl.text.trim(),
        landmark: _landmarkCtrl.text.trim(),
        phone: formatIndiaPhone(_phoneCtrl.text),
        isDefault: _isDefault,
      );

      var savedAddress = updated;
      if (!kUseMockData) {
        savedAddress = _isEditing
            ? await ref
                .read(phase3ApiServiceProvider)
                .updateAddress(updated)
            : await ref
                .read(phase3ApiServiceProvider)
                .createAddress(updated);
      }

      final List<SavedAddressItem> nextList;
      if (_isEditing) {
        nextList = [
          for (final a in _allAddresses)
            if (a.id == savedAddress.id)
              savedAddress
            else
              savedAddress.isDefault ? a.copyWith(isDefault: false) : a,
        ];
      } else {
        nextList = [
          for (final a in _allAddresses)
            savedAddress.isDefault ? a.copyWith(isDefault: false) : a,
          savedAddress,
        ];
      }

      await SavedAddressItem.saveForUser(widget.userId, nextList);
      if (!mounted) return;
      Navigator.of(context).pop(
        _isEditing ? AddressFormOutcome.updated : AddressFormOutcome.saved,
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _saveError =
              "We couldn't save your address. Please try again. All of your entered details have been preserved below.";
        });
      }
    }
  }

  Future<void> _removeAddress() async {
    final existing = widget.existingAddress;
    if (existing == null) return;
    final confirmed = await showRemoveAddressConfirmDialog(
      context,
      address: existing,
    );
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).deleteAddress(existing.id);
      } catch (_) {
        if (mounted) {
          setState(() {
            _saveError =
                "We couldn't remove this address right now. Please try again.";
          });
        }
        return;
      }
    }
    final nextList = _allAddresses.where((a) => a.id != existing.id).toList();
    await SavedAddressItem.saveForUser(widget.userId, nextList);
    if (mounted) {
      Navigator.of(context).pop(AddressFormOutcome.removed);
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
        _isEditing ? 'Edit Address' : 'Add New Address',
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
    );

    if (_loading) {
      return Scaffold(appBar: appBar, body: const _AddEditAddressSkeleton());
    }

    if (!_isEditing && _allAddresses.length >= kMaxSavedAddresses) {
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
                      Icons.location_off_outlined,
                      color: Color(0xFFD97706),
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Maximum of $kMaxSavedAddresses addresses reached',
                    textAlign: TextAlign.center,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'You already have $kMaxSavedAddresses saved addresses. Remove an existing address in Manage Addresses before adding a new one.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Manage Addresses'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final addressTypeSelector = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Address Type',
          style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 2),
        Text(
          'Choose how you want to identify this address.',
          style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 11.5),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < kAddressCategories.length; i++) ...[
              if (i > 0) const SizedBox(width: 10),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => setState(() {
                    _category = kAddressCategories[i];
                    _labelError = null;
                  }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: _category == kAddressCategories[i]
                          ? (isDark
                              ? const Color(0xFF0E3E3A)
                              : const Color(0xFFD8F6EF))
                          : surfaceColor,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: _category == kAddressCategories[i]
                            ? primaryColor
                            : borderColor,
                        width: _category == kAddressCategories[i] ? 1.5 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          iconForAddressCategory(kAddressCategories[i]),
                          size: 20,
                          color: _category == kAddressCategories[i]
                              ? primaryColor
                              : subtleText,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          kAddressCategories[i],
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: _category == kAddressCategories[i]
                                ? FontWeight.w700
                                : FontWeight.w600,
                            color: _category == kAddressCategories[i]
                                ? primaryColor
                                : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        if (_category != 'Other')
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color:
                  isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF134E4A)
                    : const Color(0xFF99F6E4),
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 16, color: primaryColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'This address will be labeled automatically as $_category.',
                    style: textTheme.bodySmall?.copyWith(
                      color: primaryColor,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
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
                Text(
                  'Address Label *',
                  style: textTheme.labelMedium
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _customLabelCtrl,
                  maxLength: 50,
                  decoration: InputDecoration(
                    hintText: "Example: Parents' Home",
                    errorText: _labelError,
                  ),
                ),
                Text(
                  'Give this address a recognizable name (up to 50 characters). Whitespace-only labels are not allowed.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
      ],
    );

    final contactCard = Container(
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
            'Enter the details associated with this address.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Recipient Name *',
                style:
                    textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (patient != null && patient.fullName.trim().isNotEmpty)
                InkWell(
                  onTap: () => _recipientCtrl.text = patient.fullName,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD8F6EF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Use My Name',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _recipientCtrl,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              hintText: 'Enter full name',
              prefixIcon: const Icon(Icons.person_outline_rounded, size: 18),
              errorText: _recipientError,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Contact Number (Optional)',
                style:
                    textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (patient != null && patient.phone.trim().isNotEmpty)
                InkWell(
                  onTap: () =>
                      _phoneCtrl.text = stripIndiaDialCode(patient.phone),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD8F6EF),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Use My Phone Number',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          HealoraPhoneField(controller: _phoneCtrl),
          const SizedBox(height: 6),
          Text(
            'Editing these details will not change your main Healora profile.',
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );

    final addressDetailsCard = Container(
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
            'Country *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          InputDecorator(
            decoration: const InputDecoration(),
            child: Text(
              _country,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Address Details',
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            _country == 'India'
                ? 'India address format with State / Union Territory and 6-digit PIN code.'
                : 'Supports international regions and alphanumeric postal codes.',
            style: textTheme.bodySmall?.copyWith(color: subtleText, fontSize: 11.5),
          ),
          const SizedBox(height: 14),
          Text(
            'House / Flat / Building *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _houseCtrl,
            decoration: InputDecoration(
              hintText: 'Enter house number or building name',
              errorText: _houseError,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Street / Road (Optional)',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _streetCtrl,
            decoration: const InputDecoration(
              hintText: 'Enter street or road name',
            ),
          ),
          if (_country == 'India') ...[
            const SizedBox(height: 12),
            Text(
              'Area / Locality (Optional)',
              style:
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _areaCtrl,
              decoration: const InputDecoration(
                hintText: 'Enter area or locality',
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'City *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _cityCtrl,
            decoration: InputDecoration(
              hintText: 'Enter city',
              errorText: _cityError,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _country == 'India'
                ? 'State / Union Territory *'
                : 'State / Province / Region *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          if (_country == 'India')
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () async {
                final chosen = await showStatePickerSheet(
                  context,
                  current: _indianState,
                );
                if (chosen != null && mounted) {
                  setState(() {
                    _stateManuallyPicked = true;
                    _indianState = chosen;
                    if (_submitted) _runValidation();
                  });
                }
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  suffixIcon: _resolvingState
                      ? const Padding(
                          padding: EdgeInsets.all(14),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : const Icon(Icons.keyboard_arrow_down_rounded),
                  errorText: _stateError,
                ),
                child: Text(
                  _indianState.isEmpty
                      ? 'Select state or union territory'
                      : _indianState,
                  style: TextStyle(
                    color: _indianState.isEmpty ? subtleText : null,
                    fontWeight: _indianState.isEmpty
                        ? FontWeight.w400
                        : FontWeight.w600,
                  ),
                ),
              ),
            )
          else
            TextField(
              controller: _intlStateCtrl,
              decoration: InputDecoration(
                hintText: 'Enter state, province, or region',
                errorText: _stateError,
              ),
            ),
          const SizedBox(height: 12),
          Text(
            _country == 'India' ? 'PIN Code *' : 'ZIP Code / Postal Code *',
            style: textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: _pinCtrl,
            keyboardType:
                _country == 'India' ? TextInputType.number : TextInputType.text,
            maxLength: _country == 'India' ? 6 : 12,
            decoration: InputDecoration(
              hintText: _country == 'India'
                  ? 'Enter 6-digit PIN code'
                  : 'Enter postal code',
              counterText: '',
              errorText: _pinError,
            ),
          ),
          if (_country == 'India') ...[
            const SizedBox(height: 12),
            Text(
              'Nearby Landmark (Optional)',
              style:
                  textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _landmarkCtrl,
              decoration: const InputDecoration(
                hintText: 'Enter a nearby landmark',
              ),
            ),
          ],
        ],
      ),
    );

    final previewCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                iconForAddressCategory(_category),
                size: 16,
                color: primaryColor,
              ),
              const SizedBox(width: 6),
              Text(
                'ADDRESS PREVIEW',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.7,
                  color: subtleText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '$_resolvedLabel${_recipientCtrl.text.trim().isNotEmpty ? ' · ${_recipientCtrl.text.trim()}' : ''}',
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            _previewLines.isEmpty
                ? 'Updates automatically as you enter your details.'
                : _previewLines,
            style: textTheme.bodySmall?.copyWith(
              color: subtleText,
              fontSize: 12,
              height: 1.35,
            ),
          ),
        ],
      ),
    );

    final defaultToggleCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isDefault ? primaryColor : borderColor,
          width: _isDefault ? 1.4 : 1,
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
                      'Set as Default Address',
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Use this as your preferred address for supported services.',
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
              AppSwitch(value: _isDefault, onChanged: _toggleDefault),
            ],
          ),
          if (_isDefault) ...[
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
                  Icon(LucideIcons.circleCheck, size: 15, color: primaryColor),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'This address will be set as your default when saved.',
                      style: textTheme.bodySmall?.copyWith(
                        color: primaryColor,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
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

    final privacyCard = Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFD8F6EF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF134E4A) : const Color(0xFF99F6E4),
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
                  'Your address stays in your control.',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Manage the location information you choose to save.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 11.5,
                  ),
                ),
                const SizedBox(height: 6),
                InkWell(
                  onTap: () {
                    if (GoRouter.maybeOf(context) != null) {
                      context.push('/privacy');
                    }
                  },
                  child: Text(
                    'Privacy & Data Management',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final hasValidationErrors = _submitted &&
        (_labelError != null ||
            _recipientError != null ||
            _houseError != null ||
            _cityError != null ||
            _stateError != null ||
            _pinError != null);

    final banners = <Widget>[
      if (_saveError != null) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF3A181B) : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFCA5A5)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _saveError!,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.error,
                  minimumSize: const Size(0, 38),
                ),
                onPressed: _isSaving ? null : _saveAddress,
                child: const Text('Retry Save'),
              ),
            ],
          ),
        ),
      ],
      if (hasValidationErrors) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF3A181B) : const Color(0xFFFEF2F2),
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
                  'Please complete the required fields highlighted below before saving.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      if (_duplicatePromptShown && !_confirmedDuplicate) ...[
        Container(
          margin: const EdgeInsets.only(bottom: 14),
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'This address looks familiar.',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'You may already have a similar address saved. You can review it or continue saving this one.',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Review Existing'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 38),
                      ),
                      onPressed: () {
                        _confirmedDuplicate = true;
                        _saveAddress();
                      },
                      child: const Text('Continue Saving'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ];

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
                onPressed: _isSaving ? null : _saveAddress,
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
                      ? 'Saving Address...'
                      : (_saveError != null
                          ? 'Retry Save'
                          : (_isEditing ? 'Save Changes' : 'Save Address')),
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

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 310,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 12, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isEditing
                              ? 'Keep your address up to date.'
                              : 'Make care feel closer.',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _isEditing
                              ? 'Review and update your saved location information.'
                              : 'Save an address to keep your location information ready whenever you need it.',
                          style: textTheme.bodySmall?.copyWith(color: subtleText),
                        ),
                        const SizedBox(height: 16),
                        addressTypeSelector,
                        const SizedBox(height: 14),
                        previewCard,
                        const SizedBox(height: 14),
                        privacyCard,
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(12, 16, 20, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ...banners,
                              contactCard,
                              const SizedBox(height: 14),
                              addressDetailsCard,
                              const SizedBox(height: 14),
                              defaultToggleCard,
                              if (_isEditing) ...[
                                const SizedBox(height: 14),
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.error,
                                    backgroundColor: isDark
                                        ? const Color(0xFF3A181B)
                                        : const Color(0xFFFEF2F2),
                                    side: BorderSide(
                                      color:
                                          AppColors.error.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  onPressed: _isSaving ? null : _removeAddress,
                                  icon: const Icon(LucideIcons.trash2, size: 17),
                                  label: const Text(
                                    'Remove Address',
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
                  ),
                ),
              ],
            );
          }

          return Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...banners,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isEditing
                                      ? 'Keep your address up to date.'
                                      : 'Make care feel closer.',
                                  style: textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _isEditing
                                      ? 'Review and update your saved location information.'
                                      : 'Save an address to keep your location information ready whenever you need it.',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: subtleText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0E3E3A)
                                  : const Color(0xFFD8F6EF),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              iconForAddressCategory(_category),
                              size: 20,
                              color: primaryColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      addressTypeSelector,
                      const SizedBox(height: 14),
                      contactCard,
                      const SizedBox(height: 14),
                      addressDetailsCard,
                      const SizedBox(height: 14),
                      previewCard,
                      const SizedBox(height: 14),
                      defaultToggleCard,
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
                          ),
                          onPressed: _isSaving ? null : _removeAddress,
                          icon: const Icon(LucideIcons.trash2, size: 17),
                          label: const Text(
                            'Remove Address',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      privacyCard,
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

class _AddEditAddressSkeleton extends StatelessWidget {
  const _AddEditAddressSkeleton();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final boxColor = isDark ? AppColors.darkSurfaceAlt : const Color(0xFFE2E8F0);
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 66,
                    decoration: BoxDecoration(
                      color: boxColor.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < 2; i++) ...[
            Container(
              height: 160,
              decoration: BoxDecoration(
                color: boxColor.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}
