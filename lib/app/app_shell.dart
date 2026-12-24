import 'package:material_ui/material_ui.dart';

import '../core/design_system/app_breakpoints.dart';
import '../features/agents/presentation/agents_page.dart';
import '../features/office/presentation/office_page.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/tasks/presentation/tasks_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  static const _destinations = <_AppDestination>[
    _AppDestination(
      label: 'Office',
      icon: Icons.apartment_outlined,
      selectedIcon: Icons.apartment_rounded,
    ),
    _AppDestination(
      label: 'Tasks',
      icon: Icons.task_alt_outlined,
      selectedIcon: Icons.task_alt_rounded,
    ),
    _AppDestination(
      label: 'Agents',
      icon: Icons.groups_outlined,
      selectedIcon: Icons.groups_rounded,
    ),
    _AppDestination(
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings_rounded,
    ),
  ];

  static const _pages = <Widget>[
    OfficePage(),
    TasksPage(),
    AgentsPage(),
    SettingsPage(),
  ];

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  void _selectDestination(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final compact = AppBreakpoints.isCompact(width);
        final expanded = AppBreakpoints.isExpanded(width);

        return Scaffold(
          appBar: AppBar(
            title: Text(
              AppShell._destinations[_selectedIndex].label == 'Office'
                  ? 'Astra Office'
                  : AppShell._destinations[_selectedIndex].label,
            ),
          ),
          body: Row(
            children: [
              if (!compact)
                NavigationRail(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectDestination,
                  extended: expanded,
                  labelType: expanded
                      ? NavigationRailLabelType.none
                      : NavigationRailLabelType.all,
                  destinations: [
                    for (final destination in AppShell._destinations)
                      NavigationRailDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: Text(destination.label),
                      ),
                  ],
                ),
              if (!compact) const VerticalDivider(width: 1),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: AppShell._pages,
                ),
              ),
            ],
          ),
          bottomNavigationBar: compact
              ? NavigationBar(
                  selectedIndex: _selectedIndex,
                  onDestinationSelected: _selectDestination,
                  destinations: [
                    for (final destination in AppShell._destinations)
                      NavigationDestination(
                        icon: Icon(destination.icon),
                        selectedIcon: Icon(destination.selectedIcon),
                        label: destination.label,
                      ),
                  ],
                )
              : null,
        );
      },
    );
  }
}

class _AppDestination {
  const _AppDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}
