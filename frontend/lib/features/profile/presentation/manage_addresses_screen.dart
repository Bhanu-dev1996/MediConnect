import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/profile/presentation/add_edit_address_screen.dart';
import 'package:mediconnect/features/profile/presentation/addresses_data.dart';
import 'package:mediconnect/features/profile/presentation/addresses_sheets.dart';

class ManageAddressesScreen extends ConsumerStatefulWidget {
  const ManageAddressesScreen({super.key, this.userId});

  final String? userId;

  @override
  ConsumerState<ManageAddressesScreen> createState() =>
      _ManageAddressesScreenState();
}

class _ManageAddressesScreenState extends ConsumerState<ManageAddressesScreen> {
  List<SavedAddressItem> _addresses = const [];
  bool _loading = true;
  String? _loadError;
  String? _actionError;

  String get _resolvedUserId =>
      widget.userId ??
      ref.read(authControllerProvider).value?.id ??
      'guest-patient';

  @override
  void initState() {
    super.initState();
    _loadAddresses();
  }

  Future<void> _loadAddresses() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      List<SavedAddressItem> list;
      if (!kUseMockData) {
        try {
          list = await ref.read(phase3ApiServiceProvider).fetchAddresses();
          await SavedAddressItem.saveForUser(_resolvedUserId, list);
        } catch (_) {
          list = await SavedAddressItem.loadForUser(_resolvedUserId);
        }
      } else {
        list = await SavedAddressItem.loadForUser(_resolvedUserId);
      }
      if (mounted) {
        setState(() {
          _addresses = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadError =
              "We couldn't connect to load your saved addresses right now. Please check your connection and try again.";
          _loading = false;
        });
      }
    }
  }

  Future<void> _persistAndNotify(
    List<SavedAddressItem> next,
    String message, {
    List<SavedAddressItem>? undoSnapshot,
    SavedAddressItem? deletedAddress,
  }) async {
    try {
      await SavedAddressItem.saveForUser(_resolvedUserId, next);
      final reloaded = await SavedAddressItem.loadForUser(_resolvedUserId);
      if (!mounted) return;
      setState(() {
        _addresses = reloaded;
        _actionError = null;
      });
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          action: undoSnapshot != null
              ? SnackBarAction(
                  label: 'Undo',
                  onPressed: () async {
                    if (!kUseMockData && deletedAddress != null) {
                      try {
                        await ref
                            .read(phase3ApiServiceProvider)
                            .createAddress(deletedAddress);
                        final fresh = await ref
                            .read(phase3ApiServiceProvider)
                            .fetchAddresses();
                        await SavedAddressItem.saveForUser(
                          _resolvedUserId,
                          fresh,
                        );
                        if (mounted) setState(() => _addresses = fresh);
                        return;
                      } catch (_) {}
                    }
                    await SavedAddressItem.saveForUser(
                      _resolvedUserId,
                      undoSnapshot,
                    );
                    final restored =
                        await SavedAddressItem.loadForUser(_resolvedUserId);
                    if (mounted) setState(() => _addresses = restored);
                  },
                )
              : SnackBarAction(label: 'Dismiss', onPressed: () {}),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _actionError =
              'Something went wrong while saving your changes. Your previous address list is still active.';
        });
      }
    }
  }

  Future<void> _openAddressForm({SavedAddressItem? existing}) async {
    final outcome = await Navigator.of(context).push<AddressFormOutcome>(
      MaterialPageRoute<AddressFormOutcome>(
        builder: (_) => AddEditAddressScreen(
          userId: _resolvedUserId,
          existingAddress: existing,
        ),
      ),
    );
    if (outcome == null || !mounted) return;
    await _loadAddresses();
    if (!mounted) return;
    final msg = switch (outcome) {
      AddressFormOutcome.saved => 'Address added successfully',
      AddressFormOutcome.updated => 'Address updated successfully',
      AddressFormOutcome.removed => 'Address removed',
    };
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        action: SnackBarAction(label: 'OK', onPressed: () {}),
      ),
    );
  }

  Future<void> _handleAddAddress() async {
    if (_addresses.length >= kMaxSavedAddresses) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Maximum of 5 addresses reached. Remove an existing address to add a new one.',
          ),
        ),
      );
      return;
    }
    await _openAddressForm();
  }

  Future<void> _handleEditAddress(SavedAddressItem address) async {
    await _openAddressForm(existing: address);
  }

  Future<void> _handleSetDefault(SavedAddressItem address) async {
    final confirmed = await showSetDefaultAddressConfirmDialog(
      context,
      address: address,
    );
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).setDefaultAddress(address.id);
      } catch (_) {
        if (mounted) {
          setState(() {
            _actionError =
                'Something went wrong while updating your default address.';
          });
        }
        return;
      }
    }
    final prevSnapshot = List<SavedAddressItem>.from(_addresses);
    final next = [
      for (final a in _addresses) a.copyWith(isDefault: a.id == address.id),
    ];
    await _persistAndNotify(
      next,
      '${address.label} set as default address',
      undoSnapshot: prevSnapshot,
    );
  }

  Future<void> _handleChooseDefault() async {
    if (_addresses.isEmpty) return;
    final chosenId = await showChooseDefaultAddressSheet(
      context,
      addresses: _addresses,
    );
    if (chosenId == null || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).setDefaultAddress(chosenId);
      } catch (_) {
        if (mounted) {
          setState(() {
            _actionError =
                'Something went wrong while updating your default address.';
          });
        }
        return;
      }
    }
    final prevSnapshot = List<SavedAddressItem>.from(_addresses);
    final chosen = _addresses.where((a) => a.id == chosenId).firstOrNull;
    final next = [
      for (final a in _addresses) a.copyWith(isDefault: a.id == chosenId),
    ];
    await _persistAndNotify(
      next,
      '${chosen?.label ?? 'Address'} set as default address',
      undoSnapshot: prevSnapshot,
    );
  }

  Future<void> _handleRemoveAddress(SavedAddressItem address) async {
    final confirmed = await showRemoveAddressConfirmDialog(
      context,
      address: address,
    );
    if (!confirmed || !mounted) return;
    if (!kUseMockData) {
      try {
        await ref.read(phase3ApiServiceProvider).deleteAddress(address.id);
      } catch (_) {
        if (mounted) {
          setState(() {
            _actionError =
                'Something went wrong while removing this address. Your saved list is still active.';
          });
        }
        return;
      }
    }
    final prevSnapshot = List<SavedAddressItem>.from(_addresses);
    final next = _addresses.where((a) => a.id != address.id).toList();
    await _persistAndNotify(
      next,
      'Address removed',
      undoSnapshot: prevSnapshot,
      deletedAddress: address,
    );
  }

  Future<void> _handleCopyAddress(SavedAddressItem address) async {
    await Clipboard.setData(ClipboardData(text: address.copyableSummary));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Address copied to clipboard')),
    );
  }

  Future<void> _handleAddressOptions(SavedAddressItem address) async {
    final action = await showAddressOptionsSheet(context, address: address);
    if (action == null || !mounted) return;
    switch (action) {
      case AddressOptionAction.setDefault:
        await _handleSetDefault(address);
      case AddressOptionAction.edit:
        await _handleEditAddress(address);
      case AddressOptionAction.copy:
        await _handleCopyAddress(address);
      case AddressOptionAction.remove:
        await _handleRemoveAddress(address);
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

    final hasDefault = _addresses.any((a) => a.isDefault);
    final atLimit = _addresses.length >= kMaxSavedAddresses;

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
        'Manage Addresses',
        style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
      ),
      actions: [
        Center(
          child: Padding(
            padding: const EdgeInsets.only(right: 16),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _loading || atLimit ? null : _handleAddAddress,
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
                  Icons.add_location_alt_outlined,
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
      return Scaffold(appBar: appBar, body: const _ManageAddressesSkeleton());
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
                    'Unable to load addresses',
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
                      onPressed: _loadAddresses,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Try Again'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Go Back'),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
                      'Your location, your control.',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Saved addresses are used only for the healthcare services you request inside Healora. We do not track your live location in the background.',
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: () {
              if (GoRouter.maybeOf(context) != null) {
                context.push('/privacy');
              }
            },
            child: Text(
              'Manage Privacy',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (_addresses.isEmpty) {
      return Scaffold(
        appBar: appBar,
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Care, wherever you are.',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Manage your saved addresses and keep your location details up to date.',
                style: textTheme.bodySmall?.copyWith(color: subtleText),
              ),
              const SizedBox(height: 20),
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
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        LucideIcons.mapPin,
                        size: 28,
                        color: primaryColor,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'No saved addresses yet',
                      textAlign: TextAlign.center,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Add your home, work, or other preferred locations to save time when booking appointments or services.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall?.copyWith(color: subtleText),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _handleAddAddress,
                        icon: const Icon(
                          Icons.add_location_alt_outlined,
                          size: 18,
                        ),
                        label: const Text(
                          'Add Your First Address',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              privacyCard,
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
                      'YOUR SAVED LOCATIONS',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Healthcare closer to\nhome.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Keep your important addresses organized in one place.',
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
                  Icons.home_outlined,
                  color: Colors.white,
                  size: 21,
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
                'Saved Addresses',
                style: TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${_addresses.length} ${_addresses.length == 1 ? 'address' : 'addresses'}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );

    final usageCard = Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? const Color(0xFF0E3E3A)
                      : const Color(0xFFD8F6EF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: primaryColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'How your saved addresses are used',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final bullet in const [
            'Pre-fill your preferred location when scheduling appointments.',
            'Switch easily between Home, Work, and Other saved locations.',
            'Update or remove any address whenever your details change.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    LucideIcons.circleCheck,
                    size: 15,
                    color: primaryColor,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      bullet,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtleText,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );

    final bottomButtonLabel = atLimit
        ? 'Limit Reached ($kMaxSavedAddresses of $kMaxSavedAddresses)'
        : (_addresses.length == 1
            ? 'Add Another Address'
            : 'Add New Address');

    final bottomBar = Container(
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
            onPressed: atLimit ? null : _handleAddAddress,
            icon: Icon(
              atLimit ? Icons.block_rounded : Icons.add_location_alt_outlined,
              size: 18,
            ),
            label: Text(
              bottomButtonLabel,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );

    final addressListColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_actionError != null) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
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
                  'Could not update default address',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.error,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _actionError!,
                  style: textTheme.bodySmall?.copyWith(color: subtleText),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.error,
                        minimumSize: const Size(0, 36),
                      ),
                      onPressed: _loadAddresses,
                      child: const Text('Retry'),
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => setState(() => _actionError = null),
                      child: const Text('Dismiss'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
        if (!hasDefault) ...[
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
                Row(
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: AppColors.warningText,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'No default address selected',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Choose a default address to speed up future bookings and service requests.',
                  style: textTheme.bodySmall?.copyWith(
                    color: subtleText,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 38),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _handleChooseDefault,
                  child: const Text(
                    'Choose Default',
                    style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (atLimit) ...[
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Maximum of $kMaxSavedAddresses addresses reached',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'You can save up to $kMaxSavedAddresses addresses in your Healora profile. Remove an existing address if you need to add a new one.',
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
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Saved Addresses (${_addresses.length})',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            if (atLimit)
              Text(
                '$kMaxSavedAddresses / $kMaxSavedAddresses saved',
                style: textTheme.bodySmall?.copyWith(
                  color: subtleText,
                  fontWeight: FontWeight.w600,
                ),
              )
            else
              TextButton(
                style: TextButton.styleFrom(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _handleAddAddress,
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
        for (final address in _addresses) ...[
          _SavedAddressCard(
            address: address,
            onSetDefault: () => _handleSetDefault(address),
            onEdit: () => _handleEditAddress(address),
            onRemove: () => _handleRemoveAddress(address),
            onMore: () => _handleAddressOptions(address),
          ),
          const SizedBox(height: 12),
        ],
        if (_addresses.length == 1) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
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
                        'Need another address?',
                        style: textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Save a work or family address for quick selection.',
                        style: textTheme.bodySmall?.copyWith(
                          color: subtleText,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                TextButton(
                  onPressed: _handleAddAddress,
                  child: Text(
                    'Add',
                    style: TextStyle(
                      color: primaryColor,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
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
                          'Care, wherever you are.',
                          style: textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Manage your saved addresses and keep your location details up to date.',
                          style: textTheme.bodySmall?.copyWith(color: subtleText),
                        ),
                        const SizedBox(height: 16),
                        heroCard,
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
                              addressListColumn,
                              usageCard,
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
                      Text(
                        'Care, wherever you are.',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Manage your saved addresses and keep your location details up to date.',
                        style: textTheme.bodySmall?.copyWith(color: subtleText),
                      ),
                      const SizedBox(height: 14),
                      heroCard,
                      const SizedBox(height: 16),
                      addressListColumn,
                      usageCard,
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

class _SavedAddressCard extends StatelessWidget {
  const _SavedAddressCard({
    required this.address,
    required this.onSetDefault,
    required this.onEdit,
    required this.onRemove,
    required this.onMore,
  });

  final SavedAddressItem address;
  final VoidCallback onSetDefault;
  final VoidCallback onEdit;
  final VoidCallback onRemove;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = isDark ? AppColors.secondary : AppColors.primary;
    final border = isDark ? AppColors.darkBorder : AppColors.border;
    final surface = isDark ? AppColors.darkSurface : AppColors.surface;
    final subtle = Theme.of(context).colorScheme.onSurfaceVariant;
    final textTheme = Theme.of(context).textTheme;

    final cat = address.resolvedCategory;
    final catColors = colorsForAddressCategory(cat, isDark, primary);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: address.isDefault
              ? primary.withValues(alpha: 0.45)
              : border,
          width: address.isDefault ? 1.4 : 1,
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
                  color: catColors.bg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  iconForAddressCategory(cat),
                  size: 19,
                  color: catColors.fg,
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
                            address.label,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: address.isDefault
                                ? (isDark
                                    ? const Color(0xFF0E3E3A)
                                    : const Color(0xFFCCFBF1))
                                : (isDark
                                    ? AppColors.darkSurfaceAlt
                                    : const Color(0xFFF1F5F9)),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            address.isDefault
                                ? 'Default'
                                : address.categoryBadgeLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: address.isDefault ? primary : subtle,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (address.recipientName.trim().isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        address.recipientName,
                        style: textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      address.formattedAddress,
                      style: textTheme.bodySmall?.copyWith(
                        color: subtle,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      address.pincode.trim().isNotEmpty
                          ? 'Postal code: ${address.pincode.trim()}'
                          : 'Postal code: Not provided',
                      style: textTheme.bodySmall?.copyWith(
                        color: subtle,
                        fontSize: 11.5,
                      ),
                    ),
                    if (address.phone.trim().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(LucideIcons.phone, size: 12, color: subtle),
                          const SizedBox(width: 5),
                          Text(
                            address.phone,
                            style: textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                onPressed: onMore,
                icon: Icon(Icons.more_vert_rounded, color: subtle, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (address.isDefault)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.textPrimary,
                      side: BorderSide(color: border),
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
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.error,
                      backgroundColor: isDark
                          ? const Color(0xFF3A181B)
                          : const Color(0xFFFEF2F2),
                      side: BorderSide(
                        color: AppColors.error.withValues(alpha: 0.35),
                      ),
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onRemove,
                    icon: const Icon(LucideIcons.trash2, size: 15),
                    label: const Text(
                      'Remove',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFF0E3E3A)
                          : const Color(0xFFD8F6EF),
                      foregroundColor: primary,
                      minimumSize: const Size(0, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onSetDefault,
                    icon: const Icon(LucideIcons.circleCheck, size: 15),
                    label: const Text(
                      'Set Default',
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
                      side: BorderSide(color: border),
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

class _ManageAddressesSkeleton extends StatelessWidget {
  const _ManageAddressesSkeleton();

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
              height: 135,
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
