import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/data/remote/phase3_api_service.dart';
import 'package:mediconnect/features/auth/controllers/auth_controller.dart';
import 'package:mediconnect/features/support/presentation/help_centre_data.dart';
import 'package:mediconnect/features/support/presentation/my_support_tickets_subscreens.dart';
import 'package:mediconnect/features/support/presentation/ticket_details_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Full My Support Tickets hub matching the Healora Figma specification with
/// activity summary stats, search/status tabs, advanced filter & date-range
/// sheets, sorting, reply threads, empty/error/offline states, and tablet view.
class MySupportTicketsScreen extends ConsumerStatefulWidget {
  const MySupportTicketsScreen({
    super.key,
    this.isOffline = false,
  });

  final bool isOffline;

  @override
  ConsumerState<MySupportTicketsScreen> createState() =>
      _MySupportTicketsScreenState();
}

class _MySupportTicketsScreenState
    extends ConsumerState<MySupportTicketsScreen> {
  static const String _langPrefKey = 'healora_app_language';

  final TextEditingController _searchCtrl = TextEditingController();

  List<RecentSupportRequest> _tickets = const [];
  bool _isLoading = true;
  String? _loadError;
  String _language = 'English';
  TicketStatusTab _selectedTab = TicketStatusTab.all;
  TicketSortOption _sortOption = TicketSortOption.recentlyUpdated;
  TicketAdvancedFilters _filters = const TicketAdvancedFilters();

  @override
  void initState() {
    super.initState();
    _loadTickets();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTickets() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final lang = prefs.getString(_langPrefKey) ?? 'English';
      var loaded = await loadRecentSupportTickets();
      if (!kUseMockData) {
        try {
          loaded =
              await ref.read(phase3ApiServiceProvider).fetchSupportTickets();
          await saveAllSupportTicketsLocally(loaded);
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _language = lang;
        _tickets = loaded;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Something went wrong while retrieving your requests.';
      });
    }
  }

  Future<void> _refreshTickets() async {
    var loaded = await loadRecentSupportTickets();
    if (!kUseMockData) {
      try {
        loaded =
            await ref.read(phase3ApiServiceProvider).fetchSupportTickets();
        await saveAllSupportTicketsLocally(loaded);
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _tickets = loaded);
  }

  int get _activeCount => _tickets.where((t) => t.isActive).length;
  int get _awaitingCount =>
      _tickets.where((t) => t.status == 'Awaiting You').length;
  int get _completedCount => _tickets.where((t) => t.isCompleted).length;
  int get _resolvedCount =>
      _tickets.where((t) => t.status == 'Resolved').length;
  int get _closedCount => _tickets.where((t) => t.status == 'Closed').length;

  List<RecentSupportRequest> get _visibleTickets {
    final q = _searchCtrl.text.trim().toLowerCase();
    final now = DateTime.now();

    final list = _tickets.where((t) {
      final matchesTab = switch (_selectedTab) {
        TicketStatusTab.all => true,
        TicketStatusTab.active => t.isActive,
        TicketStatusTab.awaitingYou => t.status == 'Awaiting You',
        TicketStatusTab.resolved => t.status == 'Resolved',
        TicketStatusTab.closed => t.status == 'Closed',
      };
      if (!matchesTab) return false;

      if (_filters.statuses.isNotEmpty &&
          !_filters.statuses.contains(t.status)) {
        return false;
      }
      if (_filters.categories.isNotEmpty &&
          !_filters.categories.contains(t.category)) {
        return false;
      }
      if (_filters.unreadOnly && t.unreadReplies == 0) return false;
      if (_filters.withAttachmentsOnly && t.attachmentCount == 0) return false;

      if (_filters.datePreset != TicketDateRangePreset.anyTime &&
          t.updatedEpochMs > 0) {
        final dt = DateTime.fromMillisecondsSinceEpoch(t.updatedEpochMs);
        switch (_filters.datePreset) {
          case TicketDateRangePreset.last7Days:
            if (dt.isBefore(now.subtract(const Duration(days: 7)))) {
              return false;
            }
          case TicketDateRangePreset.last30Days:
            if (dt.isBefore(now.subtract(const Duration(days: 30)))) {
              return false;
            }
          case TicketDateRangePreset.last90Days:
            if (dt.isBefore(now.subtract(const Duration(days: 90)))) {
              return false;
            }
          case TicketDateRangePreset.custom:
            if (_filters.customStart != null &&
                dt.isBefore(_filters.customStart!)) {
              return false;
            }
            if (_filters.customEnd != null &&
                dt.isAfter(
                  _filters.customEnd!.add(const Duration(days: 1)),
                )) {
              return false;
            }
          case TicketDateRangePreset.anyTime:
            break;
        }
      }

      if (q.isEmpty) return true;
      final hay = [
        t.id,
        t.subject,
        t.category,
        t.issueType ?? '',
        t.lastSnippet,
        t.message,
        t.status,
      ].join(' ').toLowerCase();
      return hay.contains(q);
    }).toList();

    list.sort((a, b) {
      return switch (_sortOption) {
        TicketSortOption.recentlyUpdated =>
          b.updatedEpochMs.compareTo(a.updatedEpochMs),
        TicketSortOption.newestCreated =>
          b.createdEpochMs.compareTo(a.createdEpochMs),
        TicketSortOption.oldestCreated =>
          a.createdEpochMs.compareTo(b.createdEpochMs),
        TicketSortOption.awaitingResponseFirst => (b.status == 'Awaiting You'
                ? 1
                : 0)
            .compareTo(a.status == 'Awaiting You' ? 1 : 0),
        TicketSortOption.unreadResponsesFirst =>
          b.unreadReplies.compareTo(a.unreadReplies),
      };
    });

    return list;
  }

  Future<void> _openNewRequest() async {
    await context.push('/support');
    if (mounted) {
      await _refreshTickets();
    }
  }

  Future<void> _openFilterSheet() async {
    final updated = await showFilterTicketsSheet(context, initial: _filters);
    if (updated != null && mounted) {
      setState(() => _filters = updated);
    }
  }

  Future<void> _openSortSheet() async {
    final chosen = await showSortTicketsSheet(context, current: _sortOption);
    if (chosen != null && mounted) {
      setState(() => _sortOption = chosen);
    }
  }

  Future<void> _openTicket(RecentSupportRequest ticket) async {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      await router.push('/support-tickets/${ticket.id}');
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TicketDetailsScreen(
            ticketId: ticket.id,
            initialTicket: ticket,
          ),
        ),
      );
    }
    if (mounted) {
      await _refreshTickets();
    }
  }

  void _resetAllFilters() {
    _searchCtrl.clear();
    setState(() {
      _selectedTab = TicketStatusTab.all;
      _filters = const TicketAdvancedFilters();
    });
  }

  @override
  Widget build(BuildContext context) {
    final patient = ref.watch(authControllerProvider).value;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surfaceColor = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final primaryColor = isDark ? AppColors.secondary : AppColors.primary;
    final subtleText = Theme.of(context).colorScheme.onSurfaceVariant;
    final isTablet = MediaQuery.sizeOf(context).width >= 760;
    final strings = TicketStrings.forLanguage(_language);
    final visible = _visibleTickets;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _TicketsTopBar(
              title: strings.appBarTitle,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onBack: () => Navigator.of(context).maybePop(),
              onHelp: () => context.push('/help-centre'),
            ),
            Expanded(
              child: patient == null && !_isLoading
                  ? _TicketsSessionExpired(
                      subtleText: subtleText,
                      onSignIn: () => context.go('/login'),
                    )
                  : _isLoading
                      ? _TicketsLoadingSkeleton(
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                        )
                      : _loadError != null
                          ? _TicketsErrorState(
                              message: _loadError!,
                              borderColor: borderColor,
                              subtleText: subtleText,
                              onRetry: _loadTickets,
                              onBackHelp: () => context.push('/help-centre'),
                            )
                          : widget.isOffline && _tickets.isEmpty
                              ? _TicketsOfflineEmpty(
                                  subtleText: subtleText,
                                  onRetry: _loadTickets,
                                )
                              : isTablet
                                  ? _buildTabletBody(
                                      strings: strings,
                                      visible: visible,
                                      isDark: isDark,
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      primaryColor: primaryColor,
                                      subtleText: subtleText,
                                    )
                                  : _buildMobileBody(
                                      strings: strings,
                                      visible: visible,
                                      isDark: isDark,
                                      surfaceColor: surfaceColor,
                                      borderColor: borderColor,
                                      primaryColor: primaryColor,
                                      subtleText: subtleText,
                                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBody({
    required TicketStrings strings,
    required List<RecentSupportRequest> visible,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return RefreshIndicator(
      onRefresh: _refreshTickets,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (widget.isOffline) ...[
            _OfflineTicketsBanner(
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              subtleText: subtleText,
            ),
            const SizedBox(height: 12),
          ],
          Text(
            strings.heroHeading,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            strings.heroSubheading,
            style: TextStyle(fontSize: 12.5, color: subtleText, height: 1.35),
          ),
          const SizedBox(height: 14),
          _SupportActivityHeroCard(
            strings: strings,
            activeCount: _activeCount,
            awaitingCount: _awaitingCount,
            completedCount: _completedCount,
            isDark: isDark,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _openNewRequest,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: Text(
              strings.newRequestCta,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (_awaitingCount > 0) ...[
            const SizedBox(height: 12),
            _AwaitingResponseBanner(
              count: _awaitingCount,
              isDark: isDark,
              surfaceColor: surfaceColor,
              subtleText: subtleText,
              onViewRequests: () => setState(
                () => _selectedTab = TicketStatusTab.awaitingYou,
              ),
            ),
          ],
          const SizedBox(height: 14),
          _TicketSearchAndFilterRow(
            controller: _searchCtrl,
            hint: strings.searchHint,
            hasActiveFilters: _filters.isActive,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onChanged: (_) => setState(() {}),
            onClearSearch: () {
              _searchCtrl.clear();
              setState(() {});
            },
            onFilterTap: _openFilterSheet,
          ),
          if (_filters.isActive) ...[
            const SizedBox(height: 10),
            _ActiveFilterChipsRow(
              filters: _filters,
              isDark: isDark,
              primaryColor: primaryColor,
              onRemoveStatus: (s) {
                final next = Set<String>.from(_filters.statuses)..remove(s);
                setState(() => _filters = _filters.copyWith(statuses: next));
              },
              onRemoveCategory: (c) {
                final next = Set<String>.from(_filters.categories)..remove(c);
                setState(() => _filters = _filters.copyWith(categories: next));
              },
              onClearDate: () => setState(
                () => _filters = _filters.copyWith(
                  datePreset: TicketDateRangePreset.anyTime,
                  clearCustomDates: true,
                ),
              ),
              onClearUnread: () => setState(
                () => _filters = _filters.copyWith(unreadOnly: false),
              ),
              onClearAttachments: () => setState(
                () => _filters = _filters.copyWith(withAttachmentsOnly: false),
              ),
              onClearAll: () => setState(
                () => _filters = const TicketAdvancedFilters(),
              ),
            ),
          ],
          const SizedBox(height: 12),
          _StatusTabChipsStrip(
            strings: strings,
            selected: _selectedTab,
            allCount: _tickets.length,
            activeCount: _activeCount,
            awaitingCount: _awaitingCount,
            resolvedCount: _resolvedCount,
            closedCount: _closedCount,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            onSelect: (t) => setState(() => _selectedTab = t),
          ),
          const SizedBox(height: 14),
          _RequestsHeaderAndSortRow(
            title: _searchCtrl.text.trim().isNotEmpty
                ? 'Search Results'
                : strings.yourRequests,
            count: visible.length,
            sortLabel: _sortOption.label,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            subtleText: subtleText,
            onSortTap: _openSortSheet,
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            _TicketsListEmptyState(
              hasAnyTickets: _tickets.isNotEmpty,
              isActiveTabEmpty: _selectedTab == TicketStatusTab.active &&
                  _activeCount == 0 &&
                  _tickets.isNotEmpty,
              hasQueryOrFilters:
                  _searchCtrl.text.trim().isNotEmpty || _filters.isActive,
              primaryColor: primaryColor,
              borderColor: borderColor,
              subtleText: subtleText,
              onPrimaryAction: _tickets.isEmpty
                  ? _openNewRequest
                  : (_selectedTab == TicketStatusTab.active &&
                          _activeCount == 0)
                      ? _openNewRequest
                      : () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
              onSecondaryAction: _tickets.isEmpty
                  ? () => context.push('/help-centre')
                  : _resetAllFilters,
            )
          else
            for (var i = 0; i < visible.length; i++) ...[
              _TicketItemCard(
                ticket: visible[i],
                isDark: isDark,
                surfaceColor: surfaceColor,
                borderColor: borderColor,
                primaryColor: primaryColor,
                subtleText: subtleText,
                onTap: () => _openTicket(visible[i]),
              ),
              if (i < visible.length - 1) const SizedBox(height: 10),
            ],
          const SizedBox(height: 16),
          _TicketsBottomHelpCard(
            strings: strings,
            isDark: isDark,
            surfaceColor: surfaceColor,
            borderColor: borderColor,
            primaryColor: primaryColor,
            subtleText: subtleText,
            onHelpCentre: () => context.push('/help-centre'),
            onContactSupport: _openNewRequest,
          ),
        ],
      ),
    );
  }

  Widget _buildTabletBody({
    required TicketStrings strings,
    required List<RecentSupportRequest> visible,
    required bool isDark,
    required Color surfaceColor,
    required Color borderColor,
    required Color primaryColor,
    required Color subtleText,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1080),
        child: RefreshIndicator(
          onRefresh: _refreshTickets,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 36),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 340,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.isOffline) ...[
                        _OfflineTicketsBanner(
                          surfaceColor: surfaceColor,
                          borderColor: borderColor,
                          subtleText: subtleText,
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        strings.heroHeading,
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        strings.heroSubheading,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: subtleText,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SupportActivityHeroCard(
                        strings: strings,
                        activeCount: _activeCount,
                        awaitingCount: _awaitingCount,
                        completedCount: _completedCount,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: _openNewRequest,
                        icon: const Icon(Icons.add_rounded, size: 20),
                        label: Text(
                          strings.newRequestCta,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_awaitingCount > 0) ...[
                        const SizedBox(height: 12),
                        _AwaitingResponseBanner(
                          count: _awaitingCount,
                          isDark: isDark,
                          surfaceColor: surfaceColor,
                          subtleText: subtleText,
                          onViewRequests: () => setState(
                            () => _selectedTab = TicketStatusTab.awaitingYou,
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      _TicketsBottomHelpCard(
                        strings: strings,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onHelpCentre: () => context.push('/help-centre'),
                        onContactSupport: _openNewRequest,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _TicketSearchAndFilterRow(
                        controller: _searchCtrl,
                        hint: strings.searchHint,
                        hasActiveFilters: _filters.isActive,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        subtleText: subtleText,
                        onChanged: (_) => setState(() {}),
                        onClearSearch: () {
                          _searchCtrl.clear();
                          setState(() {});
                        },
                        onFilterTap: _openFilterSheet,
                      ),
                      if (_filters.isActive) ...[
                        const SizedBox(height: 10),
                        _ActiveFilterChipsRow(
                          filters: _filters,
                          isDark: isDark,
                          primaryColor: primaryColor,
                          onRemoveStatus: (s) {
                            final next = Set<String>.from(_filters.statuses)
                              ..remove(s);
                            setState(
                              () => _filters = _filters.copyWith(statuses: next),
                            );
                          },
                          onRemoveCategory: (c) {
                            final next = Set<String>.from(_filters.categories)
                              ..remove(c);
                            setState(
                              () =>
                                  _filters = _filters.copyWith(categories: next),
                            );
                          },
                          onClearDate: () => setState(
                            () => _filters = _filters.copyWith(
                              datePreset: TicketDateRangePreset.anyTime,
                              clearCustomDates: true,
                            ),
                          ),
                          onClearUnread: () => setState(
                            () => _filters = _filters.copyWith(unreadOnly: false),
                          ),
                          onClearAttachments: () => setState(
                            () => _filters = _filters.copyWith(
                              withAttachmentsOnly: false,
                            ),
                          ),
                          onClearAll: () => setState(
                            () => _filters = const TicketAdvancedFilters(),
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),
                      _StatusTabChipsStrip(
                        strings: strings,
                        selected: _selectedTab,
                        allCount: _tickets.length,
                        activeCount: _activeCount,
                        awaitingCount: _awaitingCount,
                        resolvedCount: _resolvedCount,
                        closedCount: _closedCount,
                        isDark: isDark,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        primaryColor: primaryColor,
                        onSelect: (t) => setState(() => _selectedTab = t),
                      ),
                      const SizedBox(height: 14),
                      _RequestsHeaderAndSortRow(
                        title: _searchCtrl.text.trim().isNotEmpty
                            ? 'Search Results'
                            : strings.yourRequests,
                        count: visible.length,
                        sortLabel: _sortOption.label,
                        surfaceColor: surfaceColor,
                        borderColor: borderColor,
                        subtleText: subtleText,
                        onSortTap: _openSortSheet,
                      ),
                      const SizedBox(height: 10),
                      if (visible.isEmpty)
                        _TicketsListEmptyState(
                          hasAnyTickets: _tickets.isNotEmpty,
                          isActiveTabEmpty:
                              _selectedTab == TicketStatusTab.active &&
                                  _activeCount == 0 &&
                                  _tickets.isNotEmpty,
                          hasQueryOrFilters:
                              _searchCtrl.text.trim().isNotEmpty ||
                                  _filters.isActive,
                          primaryColor: primaryColor,
                          borderColor: borderColor,
                          subtleText: subtleText,
                          onPrimaryAction: _tickets.isEmpty ||
                                  (_selectedTab == TicketStatusTab.active &&
                                      _activeCount == 0)
                              ? _openNewRequest
                              : () {
                                  _searchCtrl.clear();
                                  setState(() {});
                                },
                          onSecondaryAction: _tickets.isEmpty
                              ? () => context.push('/help-centre')
                              : _resetAllFilters,
                        )
                      else
                        for (var i = 0; i < visible.length; i++) ...[
                          _TicketItemCard(
                            ticket: visible[i],
                            isDark: isDark,
                            surfaceColor: surfaceColor,
                            borderColor: borderColor,
                            primaryColor: primaryColor,
                            subtleText: subtleText,
                            onTap: () => _openTicket(visible[i]),
                          ),
                          if (i < visible.length - 1) const SizedBox(height: 10),
                        ],
                    ],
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

class _TicketsTopBar extends StatelessWidget {
  const _TicketsTopBar({
    required this.title,
    required this.surfaceColor,
    required this.borderColor,
    required this.onBack,
    required this.onHelp,
  });

  final String title;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onBack;
  final VoidCallback onHelp;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: SizedBox(
        height: 44,
        child: Row(
          children: [
            _BarSquareIcon(
              icon: Icons.arrow_back,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onBack,
            ),
            Expanded(
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            _BarSquareIcon(
              icon: LucideIcons.circleHelp,
              iconSize: 18,
              surfaceColor: surfaceColor,
              borderColor: borderColor,
              onTap: onHelp,
            ),
          ],
        ),
      ),
    );
  }
}

class _BarSquareIcon extends StatelessWidget {
  const _BarSquareIcon({
    required this.icon,
    required this.surfaceColor,
    required this.borderColor,
    required this.onTap,
    this.iconSize = 20,
  });

  final IconData icon;
  final double iconSize;
  final Color surfaceColor;
  final Color borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 40,
          height: 40,
          child: Icon(icon, size: iconSize),
        ),
      ),
    );
  }
}

class _SupportActivityHeroCard extends StatelessWidget {
  const _SupportActivityHeroCard({
    required this.strings,
    required this.activeCount,
    required this.awaitingCount,
    required this.completedCount,
    required this.isDark,
  });

  final TicketStrings strings;
  final int activeCount;
  final int awaitingCount;
  final int completedCount;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    Widget statCol(int count, String label) {
      return Expanded(
        child: Column(
          children: [
            Text(
              '$count',
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: Colors.white.withValues(alpha: 0.86),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF0B554A), Color(0xFF083E37)]
              : const [Color(0xFF0A7465), Color(0xFF075C50)],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    strings.cardEyebrow,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Demo Support',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  LucideIcons.ticket,
                  size: 18,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            strings.cardTitle,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            strings.cardSubtitle,
            style: TextStyle(
              fontSize: 12,
              color: Colors.white.withValues(alpha: 0.88),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              statCol(activeCount, strings.activeLabel),
              statCol(awaitingCount, strings.awaitingLabel),
              statCol(completedCount, strings.completedLabel),
            ],
          ),
        ],
      ),
    );
  }
}

class _AwaitingResponseBanner extends StatelessWidget {
  const _AwaitingResponseBanner({
    required this.count,
    required this.isDark,
    required this.surfaceColor,
    required this.subtleText,
    required this.onViewRequests,
  });

  final int count;
  final bool isDark;
  final Color surfaceColor;
  final Color subtleText;
  final VoidCallback onViewRequests;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onViewRequests,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: surfaceColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF2B2416)
                    : const Color(0xFFFEF3C7),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                LucideIcons.messageSquareText,
                size: 16,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Your response is needed.',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'You have $count support ${count == 1 ? 'request' : 'requests'} waiting for your reply.',
                    style: TextStyle(fontSize: 11.5, color: subtleText),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'View Requests',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFFD97706),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: subtleText),
          ],
        ),
      ),
    );
  }
}

class _TicketSearchAndFilterRow extends StatelessWidget {
  const _TicketSearchAndFilterRow({
    required this.controller,
    required this.hint,
    required this.hasActiveFilters,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onChanged,
    required this.onClearSearch,
    required this.onFilterTap,
  });

  final TextEditingController controller;
  final String hint;
  final bool hasActiveFilters;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final ValueChanged<String> onChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onFilterTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: controller.text.isNotEmpty ? primaryColor : borderColor,
              ),
            ),
            child: Row(
              children: [
                Icon(LucideIcons.search, size: 17, color: subtleText),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
                    style: const TextStyle(fontSize: 13.5),
                    decoration: InputDecoration(
                      hintText: hint,
                      hintStyle: TextStyle(fontSize: 13, color: subtleText),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      constraints: const BoxConstraints(),
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                if (controller.text.isNotEmpty)
                  GestureDetector(
                    onTap: onClearSearch,
                    child: Icon(Icons.close_rounded, size: 17, color: subtleText),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Material(
          color: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: hasActiveFilters ? primaryColor : borderColor,
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onFilterTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(
                LucideIcons.slidersHorizontal,
                size: 18,
                color: hasActiveFilters ? primaryColor : null,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ActiveFilterChipsRow extends StatelessWidget {
  const _ActiveFilterChipsRow({
    required this.filters,
    required this.isDark,
    required this.primaryColor,
    required this.onRemoveStatus,
    required this.onRemoveCategory,
    required this.onClearDate,
    required this.onClearUnread,
    required this.onClearAttachments,
    required this.onClearAll,
  });

  final TicketAdvancedFilters filters;
  final bool isDark;
  final Color primaryColor;
  final ValueChanged<String> onRemoveStatus;
  final ValueChanged<String> onRemoveCategory;
  final VoidCallback onClearDate;
  final VoidCallback onClearUnread;
  final VoidCallback onClearAttachments;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, VoidCallback onRemove) {
      return Material(
        color: isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onRemove,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: primaryColor,
                  ),
                ),
                const SizedBox(width: 4),
                Icon(Icons.close_rounded, size: 13, color: primaryColor),
              ],
            ),
          ),
        ),
      );
    }

    return Wrap(
      spacing: 6,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final s in filters.statuses) chip(s, () => onRemoveStatus(s)),
        for (final c in filters.categories) chip(c, () => onRemoveCategory(c)),
        if (filters.datePreset != TicketDateRangePreset.anyTime)
          chip(
            filters.datePreset == TicketDateRangePreset.custom &&
                    filters.customStart != null &&
                    filters.customEnd != null
                ? '${DateFormat('d MMM').format(filters.customStart!)} - ${DateFormat('d MMM').format(filters.customEnd!)}'
                : filters.datePreset.label,
            onClearDate,
          ),
        if (filters.unreadOnly) chip('Unread only', onClearUnread),
        if (filters.withAttachmentsOnly)
          chip('With attachments', onClearAttachments),
        InkWell(
          onTap: onClearAll,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            child: Text(
              'Clear All',
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: primaryColor,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusTabChipsStrip extends StatelessWidget {
  const _StatusTabChipsStrip({
    required this.strings,
    required this.selected,
    required this.allCount,
    required this.activeCount,
    required this.awaitingCount,
    required this.resolvedCount,
    required this.closedCount,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.onSelect,
  });

  final TicketStrings strings;
  final TicketStatusTab selected;
  final int allCount;
  final int activeCount;
  final int awaitingCount;
  final int resolvedCount;
  final int closedCount;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final ValueChanged<TicketStatusTab> onSelect;

  @override
  Widget build(BuildContext context) {
    final tabs = [
      (TicketStatusTab.all, '${strings.allLabel} $allCount'),
      (TicketStatusTab.active, '${strings.activeLabel} $activeCount'),
      (TicketStatusTab.awaitingYou, '${strings.awaitingLabel} $awaitingCount'),
      (TicketStatusTab.resolved, '${strings.resolvedLabel} $resolvedCount'),
      (TicketStatusTab.closed, '${strings.closedLabel} $closedCount'),
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = tabs[index];
          final isSel = item.$1 == selected;
          return Material(
            color: isSel
                ? (isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2))
                : surfaceColor,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(
                color: isSel ? primaryColor : borderColor,
              ),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => onSelect(item.$1),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 13),
                child: Center(
                  child: Text(
                    item.$2,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: isSel ? FontWeight.w700 : FontWeight.w500,
                      color: isSel ? primaryColor : null,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _RequestsHeaderAndSortRow extends StatelessWidget {
  const _RequestsHeaderAndSortRow({
    required this.title,
    required this.count,
    required this.sortLabel,
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
    required this.onSortTap,
  });

  final String title;
  final int count;
  final String sortLabel;
  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onSortTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '$count ${count == 1 ? 'request' : 'requests'}',
                style: TextStyle(fontSize: 11.5, color: subtleText),
              ),
            ],
          ),
        ),
        Material(
          color: surfaceColor,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: borderColor),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(10),
            onTap: onSortTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(LucideIcons.arrowUpDown, size: 13, color: subtleText),
                  const SizedBox(width: 5),
                  Text(
                    sortLabel,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TicketItemCard extends StatelessWidget {
  const _TicketItemCard({
    required this.ticket,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onTap,
  });

  final RecentSupportRequest ticket;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeFg) = switch (ticket.status) {
      'Awaiting You' => (
          isDark ? const Color(0xFF0E3E3A) : const Color(0xFFDFF7F2),
          primaryColor,
        ),
      'In Progress' => (
          isDark ? const Color(0xFF2B2416) : const Color(0xFFFEF3C7),
          const Color(0xFFD97706),
        ),
      'Open' => (
          isDark ? const Color(0xFF0E3E3A) : const Color(0xFFE6F7F4),
          primaryColor,
        ),
      'Resolved' => (
          isDark ? const Color(0xFF0E3A2F) : const Color(0xFFE6F7EE),
          const Color(0xFF15803D),
        ),
      _ => (
          isDark ? AppColors.darkSurfaceAlt : const Color(0xFFF1F5F9),
          subtleText,
        ),
    };

    final icon = switch (ticket.category) {
      'Technical Issues' => LucideIcons.wrench,
      'Login & Authentication' => LucideIcons.lock,
      'Privacy & Security' => LucideIcons.shieldCheck,
      _ => LucideIcons.user,
    };

    return Material(
      color: surfaceColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0E3330)
                          : const Color(0xFFE6F7F4),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(icon, size: 14, color: primaryColor),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      ticket.id,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: subtleText,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      ticket.status,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeFg,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                ticket.subject,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                ticket.issueType != null
                    ? '${ticket.category} · ${ticket.issueType}'
                    : ticket.category,
                style: TextStyle(fontSize: 11.5, color: subtleText),
              ),
              if (ticket.lastSnippet.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  ticket.lastSnippet,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12, color: subtleText, height: 1.35),
                ),
              ],
              if (ticket.status == 'Awaiting You') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(
                      LucideIcons.triangleAlert,
                      size: 13,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 5),
                    const Expanded(
                      child: Text(
                        'Response needed',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFD97706),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF0E3E3A)
                            : const Color(0xFFDFF7F2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'Reply',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: primaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      ticket.attachmentCount > 0
                          ? '${ticket.updatedAt} · ${ticket.attachmentCount} ${ticket.attachmentCount == 1 ? 'attachment' : 'attachments'}'
                          : ticket.updatedAt,
                      style: TextStyle(fontSize: 11.5, color: subtleText),
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: subtleText,
                  ),
                ],
              ),
              if (ticket.unreadReplies > 0) ...[
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: primaryColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${ticket.unreadReplies} new ${ticket.unreadReplies == 1 ? 'reply' : 'replies'}',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: primaryColor,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TicketsBottomHelpCard extends StatelessWidget {
  const _TicketsBottomHelpCard({
    required this.strings,
    required this.isDark,
    required this.surfaceColor,
    required this.borderColor,
    required this.primaryColor,
    required this.subtleText,
    required this.onHelpCentre,
    required this.onContactSupport,
  });

  final TicketStrings strings;
  final bool isDark;
  final Color surfaceColor;
  final Color borderColor;
  final Color primaryColor;
  final Color subtleText;
  final VoidCallback onHelpCentre;
  final VoidCallback onContactSupport;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            strings.needElseTitle,
            style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 3),
          Text(
            strings.needElseSubtitle,
            style: TextStyle(fontSize: 12, color: subtleText),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: onHelpCentre,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    side: BorderSide(color: borderColor),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      strings.helpCentre,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: onContactSupport,
                  style: FilledButton.styleFrom(
                    backgroundColor: isDark
                        ? const Color(0xFF0E3E3A)
                        : const Color(0xFFD5F5EE),
                    foregroundColor: primaryColor,
                    minimumSize: const Size(0, 42),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      strings.contactSupport,
                      maxLines: 1,
                      softWrap: false,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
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

class _OfflineTicketsBanner extends StatelessWidget {
  const _OfflineTicketsBanner({
    required this.surfaceColor,
    required this.borderColor,
    required this.subtleText,
  });

  final Color surfaceColor;
  final Color borderColor;
  final Color subtleText;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        children: [
          const Icon(LucideIcons.wifiOff, size: 17, color: Color(0xFFD97706)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "You're offline. Ticket updates are currently unavailable.",
              style: TextStyle(fontSize: 12, color: subtleText),
            ),
          ),
        ],
      ),
    );
  }
}

class _TicketsListEmptyState extends StatelessWidget {
  const _TicketsListEmptyState({
    required this.hasAnyTickets,
    required this.isActiveTabEmpty,
    required this.hasQueryOrFilters,
    required this.primaryColor,
    required this.borderColor,
    required this.subtleText,
    required this.onPrimaryAction,
    required this.onSecondaryAction,
  });

  final bool hasAnyTickets;
  final bool isActiveTabEmpty;
  final bool hasQueryOrFilters;
  final Color primaryColor;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onPrimaryAction;
  final VoidCallback onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final String title;
    final String subtitle;
    final String primaryLabel;
    final String secondaryLabel;
    final IconData icon;

    if (!hasAnyTickets) {
      icon = LucideIcons.ticket;
      title = 'No support tickets yet.';
      subtitle =
          'Whenever you need help, you can submit a support request and track it here.';
      primaryLabel = 'Create Support Request';
      secondaryLabel = 'Browse Help Centre';
    } else if (isActiveTabEmpty && !hasQueryOrFilters) {
      icon = LucideIcons.circleCheck;
      title = "You're all caught up.";
      subtitle = "You don't have any active support requests right now.";
      primaryLabel = 'New Support Request';
      secondaryLabel = 'View All Tickets';
    } else {
      icon = LucideIcons.search;
      title = 'No matching tickets.';
      subtitle = 'Try a different search term or adjust your filters.';
      primaryLabel = 'Clear Search';
      secondaryLabel = 'Reset Filters';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 12),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: primaryColor.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 25, color: primaryColor),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: subtleText),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  onPressed: onPrimaryAction,
                  child: Text(primaryLabel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton(
                  onPressed: onSecondaryAction,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: borderColor),
                  ),
                  child: Text(secondaryLabel),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TicketsLoadingSkeleton extends StatelessWidget {
  const _TicketsLoadingSkeleton({
    required this.surfaceColor,
    required this.borderColor,
  });

  final Color surfaceColor;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    final shimmer = Theme.of(context).brightness == Brightness.dark
        ? AppColors.darkSurfaceAlt
        : const Color(0xFFE9EEF3);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Container(
          height: 150,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        const SizedBox(height: 12),
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: shimmer,
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        const SizedBox(height: 16),
        for (var i = 0; i < 3; i++) ...[
          Container(
            height: 112,
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _TicketsErrorState extends StatelessWidget {
  const _TicketsErrorState({
    required this.message,
    required this.borderColor,
    required this.subtleText,
    required this.onRetry,
    required this.onBackHelp,
  });

  final String message;
  final Color borderColor;
  final Color subtleText;
  final VoidCallback onRetry;
  final VoidCallback onBackHelp;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.error.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.circleAlert,
                size: 26,
                color: AppColors.error,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "Couldn't load your support tickets.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onRetry,
                child: const Text('Try Again'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: onBackHelp,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: borderColor),
                ),
                child: const Text('Back to Help Centre'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketsOfflineEmpty extends StatelessWidget {
  const _TicketsOfflineEmpty({
    required this.subtleText,
    required this.onRetry,
  });

  final Color subtleText;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.wifiOff,
                size: 25,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              "You're offline.",
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'Connect to the internet to view your support requests and submit new requests.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onRetry,
                child: const Text('Try Again'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TicketsSessionExpired extends StatelessWidget {
  const _TicketsSessionExpired({
    required this.subtleText,
    required this.onSignIn,
  });

  final Color subtleText;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: const Color(0xFFD97706).withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                LucideIcons.lock,
                size: 24,
                color: Color(0xFFD97706),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              'Your session has expired.',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'For your security, we cleared your ticket data. Please sign in again to view your support requests.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: subtleText),
            ),
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onSignIn,
                child: const Text('Sign In Again'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
