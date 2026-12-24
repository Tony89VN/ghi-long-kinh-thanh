import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_colors.dart';
import '../../core/widgets/adaptive_two_pane.dart';
import '../../providers/app_providers.dart';
import '../home/home_screen.dart';
import '../library/library_screen.dart';
import '../practice/practice_hub_screen.dart';
import '../stats_settings/stats_settings_screen.dart';

class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const double _railBreakpoint = 720;
  static const double _extendedRailBreakpoint = 1024;

  static const List<({IconData icon, IconData selectedIcon, String label})>
  _destinations = [
    (
      icon: Icons.wb_sunny_outlined,
      selectedIcon: Icons.wb_sunny_rounded,
      label: 'Hôm nay',
    ),
    (
      icon: Icons.menu_book_outlined,
      selectedIcon: Icons.menu_book_rounded,
      label: 'Thư viện',
    ),
    (
      icon: Icons.psychology_outlined,
      selectedIcon: Icons.psychology_rounded,
      label: 'Luyện tập',
    ),
    (
      icon: Icons.bar_chart_outlined,
      selectedIcon: Icons.bar_chart_rounded,
      label: 'Thống kê',
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedIndex = ref.watch(selectedTabProvider);
    final palette = context.palette;
    final hasHinge = hasVerticalHinge(context);
    final totalScreenWidth = MediaQuery.sizeOf(context).width;

    const screens = [
      HomeScreen(),
      LibraryScreen(),
      PracticeHubScreen(),
      StatsSettingsScreen(),
    ];

    void onDestinationSelected(int index) {
      if (selectedIndex != index) {
        ref.read(ttsServiceProvider).stop();
      }
      ref.read(selectedTabProvider.notifier).select(index);
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final useRail = constraints.maxWidth >= _railBreakpoint;
        final isExtended =
            constraints.maxWidth >= _extendedRailBreakpoint && !hasHinge;

        return Scaffold(
          body: Row(
            children: [
              if (useRail)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ColoredBox(
                      color: palette.surface,
                      child: SafeArea(
                        right: false,
                        child: NavigationRail(
                          selectedIndex: selectedIndex,
                          onDestinationSelected: onDestinationSelected,
                          extended: isExtended,
                          minWidth: 84,
                          minExtendedWidth: 208,
                          groupAlignment: -1.0,
                          labelType: isExtended
                              ? NavigationRailLabelType.none
                              : NavigationRailLabelType.all,
                          backgroundColor: palette.surface,
                          indicatorColor: palette.accentSoft,
                          selectedIconTheme: IconThemeData(
                            color: palette.accent,
                          ),
                          unselectedIconTheme: IconThemeData(
                            color: palette.textSecondary,
                          ),
                          selectedLabelTextStyle: TextStyle(
                            fontSize: isExtended ? 14 : 12,
                            fontWeight: FontWeight.w700,
                            color: palette.accent,
                          ),
                          unselectedLabelTextStyle: TextStyle(
                            fontSize: isExtended ? 14 : 12,
                            fontWeight: FontWeight.w500,
                            color: palette.textSecondary,
                          ),
                          leading: const SizedBox(height: 8),
                          destinations: [
                            for (final dest in _destinations)
                              NavigationRailDestination(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                icon: Icon(dest.icon),
                                selectedIcon: Icon(dest.selectedIcon),
                                label: Text(dest.label),
                              ),
                          ],
                        ),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: palette.border,
                    ),
                  ],
                )
              else
                const SizedBox.shrink(),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, bodyConstraints) {
                    final rightSafeArea = MediaQuery.paddingOf(context).right;
                    final actualOriginX = useRail
                        ? (totalScreenWidth -
                                  rightSafeArea -
                                  bodyConstraints.maxWidth)
                              .clamp(0.0, totalScreenWidth)
                        : 0.0;
                    return MediaQuery.removePadding(
                      context: context,
                      removeLeft: useRail,
                      child: AdaptiveLayoutScope(
                        originX: actualOriginX,
                        child: IndexedStack(
                          index: selectedIndex,
                          children: screens,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
          bottomNavigationBar: useRail
              ? null
              : DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border(
                      top: BorderSide(color: palette.border, width: 1),
                    ),
                  ),
                  child: NavigationBar(
                    selectedIndex: selectedIndex,
                    onDestinationSelected: onDestinationSelected,
                    destinations: [
                      for (final dest in _destinations)
                        NavigationDestination(
                          icon: Icon(dest.icon),
                          selectedIcon: Icon(dest.selectedIcon),
                          label: dest.label,
                        ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
