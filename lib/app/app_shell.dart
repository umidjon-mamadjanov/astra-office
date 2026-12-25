import 'package:material_ui/material_ui.dart';

import '../core/database/astra_database.dart';
import '../core/security/flutter_secure_secret_store.dart';
import '../core/design_system/app_breakpoints.dart';
import '../features/agents/data/local_agent_repository.dart';
import '../features/agents/data/execution_history_repository.dart';
import '../features/agents/application/task_execution_service.dart';
import '../features/agents/application/multi_agent_coordinator.dart';
import '../features/agents/presentation/agents_page.dart';
import '../features/company/data/local_company_repository.dart';
import '../features/office/presentation/office_page.dart';
import '../features/settings/data/openai_compatible_client.dart';
import '../features/settings/data/provider_connection_repository.dart';
import '../features/settings/presentation/settings_page.dart';
import '../features/projects/data/local_project_repository.dart';
import '../features/tasks/data/local_task_repository.dart';
import '../features/tasks/presentation/tasks_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.database});

  final AstraDatabase database;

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

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;

  late final LocalCompanyRepository _companies;
  late final LocalAgentRepository _agents;
  late final LocalProjectRepository _projects;
  late final LocalTaskRepository _tasks;
  late final FlutterSecureSecretStore _secretStore;
  late final ProviderConnectionRepository _providerConnections;
  late final OpenAiCompatibleClient _aiClient;
  late final TaskExecutionService _taskExecution;
  late final MultiAgentCoordinator _coordinator;
  late final ExecutionHistoryRepository _executionHistory;

  @override
  void initState() {
    super.initState();
    _companies = LocalCompanyRepository(widget.database);
    _agents = LocalAgentRepository(widget.database);
    _projects = LocalProjectRepository(widget.database);
    _tasks = LocalTaskRepository(widget.database);
    _secretStore = FlutterSecureSecretStore();
    _providerConnections = ProviderConnectionRepository(
      widget.database,
      _secretStore,
    );
    _aiClient = OpenAiCompatibleClient(secretStore: _secretStore);
    _executionHistory = ExecutionHistoryRepository(widget.database);
    _taskExecution = TaskExecutionService(
      database: widget.database,
      providers: _providerConnections,
      aiClient: _aiClient,
    );
    _coordinator = MultiAgentCoordinator(
      database: widget.database,
      tasks: _tasks,
      agents: _agents,
      execution: _taskExecution,
    );
  }

  @override
  void dispose() {
    _aiClient.close();
    super.dispose();
  }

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

        final pages = <Widget>[
          OfficePage(companies: _companies),
          TasksPage(
            companies: _companies,
            projects: _projects,
            tasks: _tasks,
            agents: _agents,
            execution: _taskExecution,
            coordinator: _coordinator,
            history: _executionHistory,
          ),
          AgentsPage(
            companies: _companies,
            agents: _agents,
            providerConnections: _providerConnections,
          ),
          SettingsPage(connections: _providerConnections, aiClient: _aiClient),
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text(
              _selectedIndex == 0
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
                child: IndexedStack(index: _selectedIndex, children: pages),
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
