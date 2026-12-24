import 'package:flutter/material.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const _compactBreakpoint = 600.0;
  static const _expandedBreakpoint = 1000.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < _compactBreakpoint;
        final isExpanded = constraints.maxWidth >= _expandedBreakpoint;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Astra Office'),
            actions: [
              IconButton(
                tooltip: 'Settings',
                onPressed: () {},
                icon: const Icon(Icons.settings_outlined),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Row(
            children: [
              if (isExpanded)
                NavigationRail(
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  destinations: const [
                    NavigationRailDestination(
                      icon: Icon(Icons.business_outlined),
                      selectedIcon: Icon(Icons.business),
                      label: Text('Office'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.groups_outlined),
                      label: Text('Agents'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(Icons.task_outlined),
                      label: Text('Tasks'),
                    ),
                  ],
                ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Padding(
                      padding: EdgeInsets.all(isCompact ? 20 : 32),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.apartment_rounded,
                            size: 52,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 20),
                          Text(
                            'Your virtual company starts here.',
                            style: Theme.of(context).textTheme.headlineMedium,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Create your company, add AI employees, and let '
                            'them collaborate on real tasks. Connect one AI '
                            'provider to get started; every employee can use '
                            'the shared default model.',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          const SizedBox(height: 24),
                          FilledButton.icon(
                            onPressed: () {},
                            icon: const Icon(Icons.add),
                            label: const Text('Create company'),
                          ),
                          if (!isCompact) ...[
                            const SizedBox(height: 16),
                            Text(
                              isExpanded
                                  ? 'Desktop workspace · foundation build'
                                  : 'Tablet workspace · foundation build',
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: isExpanded
              ? null
              : NavigationBar(
                  selectedIndex: 0,
                  onDestinationSelected: (_) {},
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.business_outlined),
                      label: 'Office',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.groups_outlined),
                      label: 'Agents',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.task_outlined),
                      label: 'Tasks',
                    ),
                  ],
                ),
        );
      },
    );
  }
}
