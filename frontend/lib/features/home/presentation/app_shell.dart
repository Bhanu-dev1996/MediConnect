import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mediconnect/core/theme/app_theme.dart';
import 'package:mediconnect/core/widgets/healora_logo.dart';
import 'package:mediconnect/features/home/controllers/home_dashboard_providers.dart';

class _NavItemSpec {
  const _NavItemSpec({
    required this.label,
    required this.icon,
  });

  final String label;
  final IconData icon;
}

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  static const _items = [
    _NavItemSpec(label: 'Home', icon: LucideIcons.house),
    _NavItemSpec(label: 'Doctors', icon: LucideIcons.stethoscope),
    _NavItemSpec(label: 'Bookings', icon: LucideIcons.calendarDays),
    _NavItemSpec(label: 'Records', icon: LucideIcons.clipboardPlus),
    _NavItemSpec(label: 'Profile', icon: LucideIcons.user),
  ];

  void _onDestinationSelected(int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentIndex = navigationShell.currentIndex;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final barBg = isDark ? AppColors.darkSurface : AppColors.surface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.border;
    final activeColor = isDark ? AppColors.secondary : AppColors.primary;
    final inactiveColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final pillColor =
        isDark ? AppColors.darkSurfaceAlt : const Color(0xFFEDF6F4);
    final isOffline = ref.watch(dashboardOfflineProvider);

    return PopScope(
      canPop: currentIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && currentIndex != 0) {
          navigationShell.goBranch(0);
        }
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useRail = constraints.maxWidth >= 840;

          final shellContent = isOffline && currentIndex != 0
              ? Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        color: isDark
                            ? const Color(0xFF3A280A)
                            : AppColors.warningBg,
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.wifi_off_rounded,
                              size: 15,
                              color: isDark
                                  ? AppColors.warning
                                  : AppColors.warningText,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "You're offline. Showing cached data.",
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.warning
                                    : AppColors.warningText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(child: navigationShell),
                  ],
                )
              : navigationShell;

          if (useRail) {
            return Scaffold(
              body: Row(
                children: [
                  NavigationRail(
                    key: const Key('tabletNavRail'),
                    selectedIndex: currentIndex,
                    onDestinationSelected: _onDestinationSelected,
                    backgroundColor: barBg,
                    labelType: NavigationRailLabelType.all,
                    useIndicator: true,
                    indicatorColor:
                        activeColor.withValues(alpha: isDark ? 0.18 : 0.12),
                    selectedIconTheme: IconThemeData(color: activeColor),
                    unselectedIconTheme: IconThemeData(color: inactiveColor),
                    selectedLabelTextStyle: TextStyle(
                      color: activeColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                    unselectedLabelTextStyle: TextStyle(
                      color: inactiveColor,
                      fontWeight: FontWeight.w500,
                      fontSize: 12,
                    ),
                    leading: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Container(
                        width: 42,
                        height: 42,
                        padding: const EdgeInsets.all(9),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF0E3E3A)
                              : AppColors.primaryContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: HealoraEmblem(size: 24, color: activeColor),
                      ),
                    ),
                    destinations: [
                      for (final item in _items)
                        NavigationRailDestination(
                          icon: Icon(item.icon),
                          label: Text(item.label),
                        ),
                    ],
                  ),
                  VerticalDivider(width: 1, thickness: 1, color: borderColor),
                  Expanded(child: shellContent),
                ],
              ),
            );
          }

          return Scaffold(
            body: shellContent,
            bottomNavigationBar: Container(
              decoration: BoxDecoration(
                color: barBg,
                border: Border(top: BorderSide(color: borderColor)),
              ),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: SafeArea(
                top: false,
                child: Container(
                  key: const Key('bottomNavBar'),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(
                    color: pillColor,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      for (var i = 0; i < _items.length; i++)
                        Expanded(
                          child: _BottomNavButton(
                            item: _items[i],
                            selected: i == currentIndex,
                            onTap: () => _onDestinationSelected(i),
                          ),
                        ),
                    ],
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

class _BottomNavButton extends StatelessWidget {
  const _BottomNavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItemSpec item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeColor = isDark ? AppColors.secondary : AppColors.primary;
    final inactiveColor =
        isDark ? AppColors.darkTextSecondary : AppColors.textSecondary;
    final color = selected ? activeColor : inactiveColor;

    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? activeColor.withValues(alpha: isDark ? 0.16 : 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(item.icon, color: color, size: 22),
              const SizedBox(height: 3),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 11.5,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
