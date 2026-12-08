import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/domain/models/facility.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

enum FacilitySortOption {
  nearest('Nearest Distance'),
  highestRated('Highest Rated'),
  alphabetical('Name (A–Z)');

  const FacilitySortOption(this.label);
  final String label;
}

class FacilitiesScreen extends ConsumerStatefulWidget {
  const FacilitiesScreen({super.key});

  @override
  ConsumerState<FacilitiesScreen> createState() => _FacilitiesScreenState();
}

class _FacilitiesScreenState extends ConsumerState<FacilitiesScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  FacilityCategory? _selectedCategory;
  double? _maxDistanceKm;
  FacilitySortOption _sortOption = FacilitySortOption.nearest;
  String _selectedCity = 'Austin, TX';
  bool _locationPermissionDenied = false;

  static const _demoCities = [
    'Austin, TX',
    'Seattle, WA',
    'Boston, MA',
    'Chicago, IL',
  ];

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _openLocationSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Choose Demo Location',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Distances and clinics below use seeded demonstration data.',
                  style: Theme.of(sheetCtx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                for (final city in _demoCities)
                  ListTile(
                    leading: const Icon(LucideIcons.mapPin, size: 18),
                    title: Text('$city (Simulated)'),
                    trailing: _selectedCity == city
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetCtx).colorScheme.primary,
                          )
                        : null,
                    onTap: () {
                      setState(() {
                        _selectedCity = city;
                        _locationPermissionDenied = false;
                      });
                      Navigator.of(sheetCtx).pop();
                    },
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.location_off_outlined,
                    color: AppColors.warning,
                  ),
                  title: const Text('Simulate Location Permission Denied'),
                  onTap: () {
                    setState(() => _locationPermissionDenied = true);
                    Navigator.of(sheetCtx).pop();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openFilterSheet() async {
    var draftCat = _selectedCategory;
    var draftDist = _maxDistanceKm;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Facility Filters',
                          style:
                              Theme.of(ctx).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                        ),
                        TextButton(
                          onPressed: () => setSheetState(() {
                            draftCat = null;
                            draftDist = null;
                          }),
                          child: const Text('Reset'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Facility Type',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('All'),
                          selected: draftCat == null,
                          onSelected: (_) =>
                              setSheetState(() => draftCat = null),
                        ),
                        for (final cat in FacilityCategory.values)
                          ChoiceChip(
                            label: Text(cat.label),
                            selected: draftCat == cat,
                            onSelected: (_) =>
                                setSheetState(() => draftCat = cat),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Maximum Simulated Distance',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelLarge
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('Any'),
                          selected: draftDist == null,
                          onSelected: (_) =>
                              setSheetState(() => draftDist = null),
                        ),
                        for (final km in [2.0, 3.0, 5.0])
                          ChoiceChip(
                            label: Text('≤ ${km.round()} km'),
                            selected: draftDist == km,
                            onSelected: (_) =>
                                setSheetState(() => draftDist = km),
                          ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      key: const Key('applyFacilityFiltersButton'),
                      onPressed: () {
                        setState(() {
                          _selectedCategory = draftCat;
                          _maxDistanceKm = draftDist;
                        });
                        Navigator.of(sheetCtx).pop();
                      },
                      child: const Text('Apply Filters'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openSortSheet() async {
    final chosen = await showModalBottomSheet<FacilitySortOption>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetCtx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Sort Facilities',
                  style: Theme.of(sheetCtx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                for (final opt in FacilitySortOption.values)
                  ListTile(
                    dense: true,
                    title: Text(opt.label),
                    trailing: _sortOption == opt
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetCtx).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetCtx).pop(opt),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null) {
      setState(() => _sortOption = chosen);
    }
  }

  List<HealthcareFacility> _filterAndSort(List<HealthcareFacility> items) {
    final q = _query.trim().toLowerCase();
    final filtered = items.where((f) {
      if (_selectedCategory != null && f.category != _selectedCategory) {
        return false;
      }
      if (_maxDistanceKm != null && f.distanceKm > _maxDistanceKm!) {
        return false;
      }
      if (q.isEmpty) return true;
      return f.name.toLowerCase().contains(q) ||
          f.category.label.toLowerCase().contains(q) ||
          f.services.any((s) => s.toLowerCase().contains(q)) ||
          f.specialties.any((s) => s.toLowerCase().contains(q));
    }).toList();

    switch (_sortOption) {
      case FacilitySortOption.nearest:
        filtered.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
      case FacilitySortOption.highestRated:
        filtered.sort((a, b) => b.rating.compareTo(a.rating));
      case FacilitySortOption.alphabetical:
        filtered.sort((a, b) => a.name.compareTo(b.name));
    }
    return filtered;
  }

  void _openDetail(HealthcareFacility facility) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      router.push('/facilities/${facility.id}');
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

    final facilitiesAsync = ref.watch(facilitiesProvider);
    final isOffline = ref.watch(dashboardOfflineProvider);

    return Scaffold(
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                  child: Row(
                    children: [
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          if (Navigator.of(context).canPop()) {
                            Navigator.of(context).pop();
                          } else {
                            context.go('/home');
                          }
                        },
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(Icons.arrow_back_rounded, size: 20),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          'Nearby Facilities',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      InkWell(
                        key: const Key('facilitiesSortButton'),
                        borderRadius: BorderRadius.circular(12),
                        onTap: _openSortSheet,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: surfaceColor,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: borderColor),
                          ),
                          child: const Icon(LucideIcons.arrowUpDown, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
                if (isOffline)
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF3A280A)
                          : AppColors.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      "You're offline. Showing cached simulated facilities.",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color:
                            isDark ? AppColors.warning : AppColors.warningText,
                      ),
                    ),
                  ),
                Expanded(
                  child: facilitiesAsync.when(
                    loading: () => ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 4,
                      itemBuilder: (_, _) => Container(
                        height: 92,
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: borderColor),
                        ),
                      ),
                    ),
                    error: (_, _) => Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.error_outline_rounded,
                              size: 36,
                              color: AppColors.error,
                            ),
                            const SizedBox(height: 10),
                            const Text('Unable to load facilities.'),
                            const SizedBox(height: 14),
                            FilledButton(
                              onPressed: () =>
                                  ref.invalidate(facilitiesProvider),
                              child: const Text('Try Again'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    data: (raw) {
                      final facilities = _filterAndSort(raw);
                      final showHero = _query.isEmpty &&
                          _selectedCategory == null &&
                          _maxDistanceKm == null &&
                          facilities.isNotEmpty;

                      return LayoutBuilder(
                        builder: (context, constraints) {
                          final isTablet = constraints.maxWidth >= 720;

                          return ListView(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                            children: [
                              InkWell(
                                key: const Key('changeLocationButton'),
                                borderRadius: BorderRadius.circular(14),
                                onTap: _openLocationSheet,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 11,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF0E3E3A)
                                        : AppColors.primaryContainer,
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LucideIcons.mapPin,
                                        size: 18,
                                        color: primaryColor,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'Selected demo location',
                                              style: textTheme.labelSmall
                                                  ?.copyWith(color: subtleText),
                                            ),
                                            Text(
                                              '$_selectedCity (Simulated distances)',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: textTheme.labelLarge
                                                  ?.copyWith(
                                                color: primaryColor,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        'Change',
                                        style: textTheme.labelMedium?.copyWith(
                                          color: primaryColor,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (_locationPermissionDenied) ...[
                                const SizedBox(height: 10),
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: AppColors.warning
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Location permission not granted',
                                        style: textTheme.labelLarge?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Using manually selected city $_selectedCity with seeded demo distances.',
                                        style: textTheme.bodySmall?.copyWith(
                                          color: subtleText,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      OutlinedButton(
                                        onPressed: _openLocationSheet,
                                        child:
                                            const Text('Choose City Manually'),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('facilitiesSearchField'),
                                      controller: _searchController,
                                      onChanged: (v) =>
                                          setState(() => _query = v),
                                      decoration: InputDecoration(
                                        hintText:
                                            'Search facilities, services...',
                                        prefixIcon: const Icon(
                                          LucideIcons.search,
                                          size: 18,
                                        ),
                                        suffixIcon: _query.isNotEmpty
                                            ? IconButton(
                                                onPressed: () {
                                                  _searchController.clear();
                                                  setState(() => _query = '');
                                                },
                                                icon: const Icon(
                                                  Icons.close_rounded,
                                                  size: 18,
                                                ),
                                              )
                                            : null,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  InkWell(
                                    key: const Key('facilitiesFilterButton'),
                                    borderRadius: BorderRadius.circular(14),
                                    onTap: _openFilterSheet,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: primaryColor,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Icon(
                                        LucideIcons.slidersHorizontal,
                                        size: 19,
                                        color: isDark
                                            ? AppColors.darkBackground
                                            : Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    Padding(
                                      padding: const EdgeInsets.only(right: 6),
                                      child: ChoiceChip(
                                        label: const Text('All'),
                                        selected: _selectedCategory == null,
                                        onSelected: (_) => setState(
                                          () => _selectedCategory = null,
                                        ),
                                      ),
                                    ),
                                    for (final cat in FacilityCategory.values)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(right: 6),
                                        child: ChoiceChip(
                                          label: Text(cat.label),
                                          selected: _selectedCategory == cat,
                                          onSelected: (_) => setState(
                                            () => _selectedCategory =
                                                _selectedCategory == cat
                                                    ? null
                                                    : cat,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              if (showHero) ...[
                                const SizedBox(height: 16),
                                InkWell(
                                  borderRadius: BorderRadius.circular(20),
                                  onTap: () => _openDetail(facilities.first),
                                  child: Container(
                                    padding: const EdgeInsets.all(18),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: isDark
                                            ? const [
                                                Color(0xFF0E4D47),
                                                Color(0xFF0A3330),
                                              ]
                                            : const [
                                                AppColors.primary,
                                                Color(0xFF0F6B60),
                                              ],
                                      ),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Flexible(
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 9,
                                                  vertical: 4,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: Colors.white
                                                      .withValues(alpha: 0.16),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    999,
                                                  ),
                                                ),
                                                child: const Text(
                                                  'FEATURED DEMO FACILITY',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                    letterSpacing: 0.9,
                                                  ),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              '${facilities.first.distanceKm} km',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 10),
                                        Text(
                                          facilities.first.name,
                                          style: textTheme.titleLarge?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '${facilities.first.operatingHours} • $_selectedCity',
                                          style: textTheme.bodySmall?.copyWith(
                                            color: Colors.white
                                                .withValues(alpha: 0.88),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Text(
                                'Facilities (${facilities.length})',
                                style: textTheme.labelLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (facilities.isEmpty)
                                Container(
                                  padding: const EdgeInsets.all(24),
                                  decoration: BoxDecoration(
                                    color: surfaceColor,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(
                                        LucideIcons.building2,
                                        size: 28,
                                        color: primaryColor,
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'No matching facilities',
                                        style: textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      OutlinedButton(
                                        onPressed: () {
                                          _searchController.clear();
                                          setState(() {
                                            _query = '';
                                            _selectedCategory = null;
                                            _maxDistanceKm = null;
                                          });
                                        },
                                        child: const Text('Reset Filters'),
                                      ),
                                    ],
                                  ),
                                )
                              else if (isTablet)
                                for (var i = 0;
                                    i < facilities.length;
                                    i += 2) ...[
                                  if (i > 0) const SizedBox(height: 12),
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: _FacilityListCard(
                                          facility: facilities[i],
                                          cityLabel: _selectedCity,
                                          isDark: isDark,
                                          primaryColor: primaryColor,
                                          borderColor: borderColor,
                                          surfaceColor: surfaceColor,
                                          subtleText: subtleText,
                                          onTap: () =>
                                              _openDetail(facilities[i]),
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: i + 1 < facilities.length
                                            ? _FacilityListCard(
                                                facility: facilities[i + 1],
                                                cityLabel: _selectedCity,
                                                isDark: isDark,
                                                primaryColor: primaryColor,
                                                borderColor: borderColor,
                                                surfaceColor: surfaceColor,
                                                subtleText: subtleText,
                                                onTap: () => _openDetail(
                                                  facilities[i + 1],
                                                ),
                                              )
                                            : const SizedBox.shrink(),
                                      ),
                                    ],
                                  ),
                                ]
                              else
                                for (final f in facilities) ...[
                                  _FacilityListCard(
                                    facility: f,
                                    cityLabel: _selectedCity,
                                    isDark: isDark,
                                    primaryColor: primaryColor,
                                    borderColor: borderColor,
                                    surfaceColor: surfaceColor,
                                    subtleText: subtleText,
                                    onTap: () => _openDetail(f),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FacilityListCard extends StatelessWidget {
  const _FacilityListCard({
    required this.facility,
    required this.cityLabel,
    required this.isDark,
    required this.primaryColor,
    required this.borderColor,
    required this.surfaceColor,
    required this.subtleText,
    required this.onTap,
  });

  final HealthcareFacility facility;
  final String cityLabel;
  final bool isDark;
  final Color primaryColor;
  final Color borderColor;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: borderColor),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0E3E3A)
                    : AppColors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                LucideIcons.building2,
                size: 21,
                color: primaryColor,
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
                          facility.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${facility.distanceKm} km',
                        style: textTheme.labelSmall?.copyWith(
                          color: primaryColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${facility.category.label} • $cityLabel (Simulated)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(color: subtleText),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    facility.operatingHours,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      fontSize: 11.5,
                      color: subtleText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: subtleText),
          ],
        ),
      ),
    );
  }
}
