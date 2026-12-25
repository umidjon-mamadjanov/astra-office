import 'package:material_ui/material_ui.dart';

import '../../company/data/local_company_repository.dart';
import '../../company/domain/company.dart';
import '../../agents/data/local_agent_repository.dart';
import '../../agents/domain/agent.dart';
import '../../agents/application/task_execution_service.dart';
import '../../agents/application/multi_agent_coordinator.dart';
import '../../agents/data/execution_history_repository.dart';
import '../../agents/presentation/execution_history_panel.dart';
import '../../projects/data/local_project_repository.dart';
import '../../projects/domain/project.dart';
import '../data/local_task_repository.dart';
import '../domain/task.dart';

class TasksPage extends StatefulWidget {
  const TasksPage({
    super.key,
    required this.companies,
    required this.projects,
    required this.tasks,
    required this.agents,
    required this.execution,
    required this.coordinator,
    required this.history,
  });

  final LocalCompanyRepository companies;
  final LocalProjectRepository projects;
  final LocalTaskRepository tasks;
  final LocalAgentRepository agents;
  final TaskExecutionService execution;
  final MultiAgentCoordinator coordinator;
  final ExecutionHistoryRepository history;

  @override
  State<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends State<TasksPage> {
  String? _selectedCompanyId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Company>>(
      stream: widget.companies.watchAll(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load companies.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final companies = snapshot.data!;
        if (companies.isEmpty) {
          return const _TaskEmptyState(
            message: 'Create a company in Office before creating projects.',
          );
        }

        final company = companies.firstWhere(
          (item) => item.id == _selectedCompanyId,
          orElse: () => companies.first,
        );

        return _CompanyProjectsView(
          company: company,
          companies: companies,
          projects: widget.projects,
          tasks: widget.tasks,
          agents: widget.agents,
          execution: widget.execution,
          coordinator: widget.coordinator,
          history: widget.history,
          onCompanyChanged: (value) {
            if (value == null) return;
            setState(() => _selectedCompanyId = value.id);
          },
        );
      },
    );
  }
}

class _CompanyProjectsView extends StatefulWidget {
  const _CompanyProjectsView({
    required this.company,
    required this.companies,
    required this.projects,
    required this.tasks,
    required this.agents,
    required this.execution,
    required this.coordinator,
    required this.history,
    required this.onCompanyChanged,
  });

  final Company company;
  final List<Company> companies;
  final LocalProjectRepository projects;
  final LocalTaskRepository tasks;
  final LocalAgentRepository agents;
  final TaskExecutionService execution;
  final MultiAgentCoordinator coordinator;
  final ExecutionHistoryRepository history;
  final ValueChanged<Company?> onCompanyChanged;

  @override
  State<_CompanyProjectsView> createState() => _CompanyProjectsViewState();
}

class _CompanyProjectsViewState extends State<_CompanyProjectsView> {
  String? _selectedProjectId;
  String? _runningTaskId;
  bool _showHistory = false;
  bool _coordinating = false;

  Future<void> _createProject() async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => const _CreateProjectDialog(),
    );
    if (result == null || result.$1.trim().isEmpty) return;

    try {
      final project = await widget.projects.create(
        companyId: widget.company.id,
        name: result.$1,
        description: result.$2,
      );
      if (mounted) setState(() => _selectedProjectId = project.id);
    } on ArgumentError {
      if (!mounted) return;
      _showMessage('Enter a project name.');
    }
  }

  Future<void> _createTask(Project project) async {
    final availableAgents = await widget.agents.getForCompany(
      widget.company.id,
    );
    if (!mounted) return;
    final result = await showDialog<(String, String, String, String)>(
      context: context,
      builder: (_) => _CreateTaskDialog(agents: availableAgents),
    );
    if (result == null || result.$1.trim().isEmpty) return;

    try {
      await widget.tasks.create(
        projectId: project.id,
        title: result.$1,
        description: result.$2,
        priority: result.$3,
        assignedAgentId: result.$4.isEmpty ? null : result.$4,
      );
    } on ArgumentError {
      if (!mounted) return;
      _showMessage('Check the task title and priority.');
    }
  }

  Future<void> _executeTask(Task task) async {
    final agentId = task.assignedAgentId;
    if (agentId == null || _runningTaskId != null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Run AI task?'),
        content: const Text(
          'The task description and agent instructions will be sent to your '
          'configured AI provider. Provider usage may incur charges.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Run task'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _runningTaskId = task.id);
    try {
      final availableAgents = await widget.agents.getForCompany(
        widget.company.id,
      );
      final agent = availableAgents.where((item) => item.id == agentId);
      if (agent.isEmpty) {
        throw StateError('The assigned agent is no longer available.');
      }
      final result = await widget.execution.execute(
        task: task,
        agent: agent.first,
      );
      if (!mounted) return;
      final markComplete = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Task result — review required'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'The AI result is saved. Review it before marking the task complete.',
                ),
                const SizedBox(height: 12),
                SelectableText(result.content),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Keep for review'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Mark complete'),
            ),
          ],
        ),
      );
      if (markComplete == true) {
        await widget.tasks.updateStatus(id: task.id, status: 'completed');
        if (mounted) _showMessage('Task marked as completed.');
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        error is StateError || error is ArgumentError
            ? error.toString().replaceFirst('Bad state: ', '')
            : 'Task execution failed. Check the provider settings.',
      );
    } finally {
      if (mounted) setState(() => _runningTaskId = null);
    }
  }

  Future<void> _runTeam(Project project) async {
    if (_coordinating || _runningTaskId != null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Run next team task?'),
        content: const Text(
          'The coordinator delegates one ready task to its assigned agent. '
          'The AI result must be reviewed and marked complete before the '
          'next task can run. Provider usage may incur charges.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Run next task'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _coordinating = true);
    try {
      final result = await widget.coordinator.runNext(
        companyId: widget.company.id,
        projectId: project.id,
      );
      if (!mounted) return;
      switch (result.state) {
        case CoordinationState.taskNeedsReview:
          final task = result.task!;
          final execution = result.execution!;
          final approved = await showDialog<bool>(
            context: context,
            builder: (context) => AlertDialog(
              title: Text('Review: ${task.title}'),
              content: SingleChildScrollView(
                child: SelectableText(execution.content),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Keep for review'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('Mark complete'),
                ),
              ],
            ),
          );
          if (approved == true) {
            await widget.tasks.updateStatus(id: task.id, status: 'completed');
            if (mounted) {
              _showMessage(
                'Task completed. Run the next team task when ready.',
              );
            }
          } else if (mounted) {
            _showMessage('Task remains in review. The team is paused.');
          }
        case CoordinationState.waitingForReview:
          _showMessage(
            'Review "${result.task?.title ?? 'the pending task'}" before continuing.',
          );
        case CoordinationState.blockedByDependencies:
          _showMessage(
            'Waiting for dependencies of "${result.task?.title ?? 'a task'}".',
          );
        case CoordinationState.completed:
          _showMessage('All assigned project tasks are complete.');
      }
    } catch (error) {
      if (!mounted) return;
      _showMessage(
        error is StateError || error is ArgumentError
            ? error.toString().replaceFirst('Bad state: ', '')
            : 'Team coordination failed. Check the project tasks and agents.',
      );
    } finally {
      if (mounted) setState(() => _coordinating = false);
    }
  }

  Future<void> _updateTaskStatus(Task task, String status) async {
    try {
      await widget.tasks.updateStatus(id: task.id, status: status);
    } on ArgumentError {
      if (!mounted) return;
      _showMessage('That task status is not supported.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Project>>(
      stream: widget.projects.watchForCompany(widget.company.id),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _TaskEmptyState(message: 'Could not load projects.');
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final projectList = snapshot.data!;
        final selectedProject = projectList.isEmpty
            ? null
            : projectList.firstWhere(
                (item) => item.id == _selectedProjectId,
                orElse: () => projectList.first,
              );

        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Projects & tasks',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _createProject,
                    icon: const Icon(Icons.create_new_folder_outlined),
                    label: const Text('New project'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              DropdownButton<Company>(
                value: widget.company,
                isExpanded: true,
                onChanged: widget.onCompanyChanged,
                items: [
                  for (final company in widget.companies)
                    DropdownMenuItem(value: company, child: Text(company.name)),
                ],
              ),
              const SizedBox(height: 16),
              if (selectedProject == null)
                const Expanded(
                  child: _TaskEmptyState(
                    message: 'No project yet. Create your first project.',
                  ),
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: DropdownButton<Project>(
                        value: selectedProject,
                        isExpanded: true,
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _selectedProjectId = value.id);
                        },
                        items: [
                          for (final project in projectList)
                            DropdownMenuItem(
                              value: project,
                              child: Text(project.name),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    FilledButton.icon(
                      onPressed: () => _createTask(selectedProject),
                      icon: const Icon(Icons.add_task),
                      label: const Text('Add task'),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: _coordinating || _runningTaskId != null
                          ? null
                          : () => _runTeam(selectedProject),
                      icon: _coordinating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.groups_2_outlined),
                      label: const Text('Run team'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => setState(() => _showHistory = false),
                      icon: const Icon(Icons.checklist_rounded),
                      label: const Text('Tasks'),
                      style: TextButton.styleFrom(
                        foregroundColor: _showHistory
                            ? null
                            : Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: () => setState(() => _showHistory = true),
                      icon: const Icon(Icons.history_rounded),
                      label: const Text('Run history'),
                      style: TextButton.styleFrom(
                        foregroundColor: _showHistory
                            ? Theme.of(context).colorScheme.primary
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (_showHistory)
                  Expanded(
                    child: ExecutionHistoryPanel(
                      repository: widget.history,
                      companyId: widget.company.id,
                    ),
                  )
                else
                  Expanded(
                    child: StreamBuilder<List<Task>>(
                      stream: widget.tasks.watchForProject(selectedProject.id),
                      builder: (context, taskSnapshot) {
                        if (taskSnapshot.hasError) {
                          return const _TaskEmptyState(
                            message: 'Could not load tasks.',
                          );
                        }
                        if (!taskSnapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final taskList = taskSnapshot.data!;
                        if (taskList.isEmpty) {
                          return const _TaskEmptyState(
                            message: 'No tasks yet. Add the first task.',
                          );
                        }

                        return ListView.separated(
                          itemCount: taskList.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final task = taskList[index];
                            return Card(
                              child: ListTile(
                                leading: const CircleAvatar(
                                  child: Icon(Icons.task_alt_rounded),
                                ),
                                title: Text(task.title),
                                subtitle: Text(
                                  '${task.priority.toUpperCase()}'
                                  '${task.description.isEmpty ? '' : ' • ${task.description}'}'
                                  '${task.assignedAgentName == null ? '' : ' • ${task.assignedAgentName}'}',
                                ),
                                trailing: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 4,
                                  children: [
                                    IconButton(
                                      tooltip: 'Run task with assigned agent',
                                      onPressed:
                                          task.assignedAgentId != null &&
                                              (task.status == 'assigned' ||
                                                  task.status == 'pending') &&
                                              _runningTaskId == null
                                          ? () => _executeTask(task)
                                          : null,
                                      icon: _runningTaskId == task.id
                                          ? const SizedBox(
                                              width: 20,
                                              height: 20,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(
                                              Icons.play_arrow_rounded,
                                            ),
                                    ),
                                    DropdownButton<String>(
                                      value: task.status,
                                      onChanged: (status) {
                                        if (status == null) return;
                                        _updateTaskStatus(task, status);
                                      },
                                      items: [
                                        for (final status
                                            in LocalTaskRepository.statuses)
                                          DropdownMenuItem(
                                            value: status,
                                            child: Text(
                                              status.replaceAll('_', ' '),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        );
                      },
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _CreateProjectDialog extends StatefulWidget {
  const _CreateProjectDialog();

  @override
  State<_CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<_CreateProjectDialog> {
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(
      context,
    ).pop((_nameController.text, _descriptionController.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create project'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Project name'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(labelText: 'Description'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Create')),
      ],
    );
  }
}

class _CreateTaskDialog extends StatefulWidget {
  const _CreateTaskDialog({required this.agents});

  final List<Agent> agents;

  @override
  State<_CreateTaskDialog> createState() => _CreateTaskDialogState();
}

class _CreateTaskDialogState extends State<_CreateTaskDialog> {
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  String _priority = 'normal';
  String _assignedAgentId = '';

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _submit() {
    Navigator.of(context).pop((
      _titleController.text,
      _descriptionController.text,
      _priority,
      _assignedAgentId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create task'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _titleController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Task title'),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descriptionController,
            decoration: const InputDecoration(labelText: 'Description'),
            maxLines: 2,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _priority,
            decoration: const InputDecoration(labelText: 'Priority'),
            items: [
              for (final priority in LocalTaskRepository.priorities)
                DropdownMenuItem(
                  value: priority,
                  child: Text(priority.toUpperCase()),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _priority = value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _assignedAgentId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Assign to agent'),
            items: [
              const DropdownMenuItem(value: '', child: Text('Unassigned')),
              for (final agent in widget.agents)
                DropdownMenuItem(
                  value: agent.id,
                  child: SizedBox(
                    width: 160,
                    child: Text(agent.name, overflow: TextOverflow.ellipsis),
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _assignedAgentId = value);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Create')),
      ],
    );
  }
}

class _TaskEmptyState extends StatelessWidget {
  const _TaskEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
import 'dart:convert';

import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/core/security/secret_store.dart';
import 'package:astra_office/features/agents/application/multi_agent_coordinator.dart';
import 'package:astra_office/features/agents/application/task_execution_service.dart';
import 'package:astra_office/features/agents/data/local_agent_repository.dart';
import 'package:astra_office/features/company/data/local_company_repository.dart';
import 'package:astra_office/features/projects/data/local_project_repository.dart';
import 'package:astra_office/features/settings/data/openai_compatible_client.dart';
import 'package:astra_office/features/settings/data/provider_connection_repository.dart';
import 'package:astra_office/features/tasks/data/local_task_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _MemorySecretStore implements SecretStore {
  final values = <String, String>{};
  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => values[key];
  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

void main() {
  late AstraDatabase database;
  late _MemorySecretStore secrets;
  late LocalCompanyRepository companies;
  late LocalProjectRepository projects;
  late LocalTaskRepository tasks;
  late LocalAgentRepository agents;
  late ProviderConnectionRepository providers;
  late String companyId;
  late String projectId;
  late String agentId;
  var requestCount = 0;

  setUp(() async {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    secrets = _MemorySecretStore();
    companies = LocalCompanyRepository(database);
    projects = LocalProjectRepository(database);
    tasks = LocalTaskRepository(database);
    agents = LocalAgentRepository(database);
    providers = ProviderConnectionRepository(database, secrets);
    requestCount = 0;
    final company = await companies.create(name: 'Coordinator test');
    companyId = company.id;
    final project = await projects.create(
      companyId: companyId,
      name: 'Website',
    );
    projectId = project.id;
    final connection = await providers.createOpenAiCompatible(
      displayName: 'Test provider',
      baseUrl: 'https://api.example.com/v1',
      apiKey: 'synthetic-secret',
      modelDisplayName: 'Test model',
      modelId: 'test-model',
    );
    final agent = await agents.create(
      companyId: companyId,
      name: 'Builder',
      role: 'Implementation',
      instructions: 'Return concise results.',
      connectionId: connection.id,
      modelProfileId: connection.modelProfileId,
    );
    agentId = agent.id;
  });

  tearDown(() async => database.close());

  MultiAgentCoordinator createCoordinator() {
    final client = OpenAiCompatibleClient(
      secretStore: secrets,
      httpClient: MockClient((_) async {
        requestCount++;
        return http.Response(
          jsonEncode({
            'model': 'test-model',
            'choices': [
              {
                'message': {'content': 'Synthetic task result.'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    return MultiAgentCoordinator(
      database: database,
      tasks: tasks,
      agents: agents,
      execution: TaskExecutionService(
        database: database,
        providers: providers,
        aiClient: client,
      ),
    );
  }

  test('delegates one priority task and pauses for human review', () async {
    final low = await tasks.create(
      projectId: projectId,
      title: 'Write documentation',
      priority: 'low',
      assignedAgentId: agentId,
    );
    final high = await tasks.create(
      projectId: projectId,
      title: 'Implement homepage',
      priority: 'high',
      assignedAgentId: agentId,
    );
    final coordinator = createCoordinator();
    final first = await coordinator.runNext(
      companyId: companyId,
      projectId: projectId,
    );
    expect(first.state, CoordinationState.taskNeedsReview);
    expect(first.task?.id, high.id);
    expect(first.execution?.content, 'Synthetic task result.');
    expect(requestCount, 1);

    final paused = await coordinator.runNext(
      companyId: companyId,
      projectId: projectId,
    );
    expect(paused.state, CoordinationState.waitingForReview);
    expect(paused.task?.id, high.id);
    expect(requestCount, 1);

    await tasks.updateStatus(id: high.id, status: 'completed');
    final second = await coordinator.runNext(
      companyId: companyId,
      projectId: projectId,
    );
    expect(second.state, CoordinationState.taskNeedsReview);
    expect(second.task?.id, low.id);
    expect(requestCount, 2);

    await tasks.updateStatus(id: low.id, status: 'completed');
    final completed = await coordinator.runNext(
      companyId: companyId,
      projectId: projectId,
    );
    expect(completed.state, CoordinationState.completed);
    final parents = await database
        .customSelect(
          "SELECT * FROM execution_runs WHERE goal LIKE 'Project coordination:%'",
        )
        .get();
    expect(parents, hasLength(1));
    expect(parents.single.read<String>('status'), 'completed');
    final handoffs = await database
        .customSelect(
          "SELECT * FROM agent_messages WHERE message_type = 'coordinator_handoff'",
        )
        .get();
    expect(handoffs, hasLength(2));
  });

  test('waits for an unassigned prerequisite before delegation', () async {
    final prerequisite = await tasks.create(
      projectId: projectId,
      title: 'Approve content outline',
    );
    final dependent = await tasks.create(
      projectId: projectId,
      title: 'Build content page',
      assignedAgentId: agentId,
    );
    await tasks.addDependency(
      taskId: dependent.id,
      dependsOnTaskId: prerequisite.id,
    );
    final coordinator = createCoordinator();
    final blocked = await coordinator.runNext(
      companyId: companyId,
      projectId: projectId,
    );
    expect(blocked.state, CoordinationState.blockedByDependencies);
    expect(blocked.task?.id, dependent.id);
    expect(requestCount, 0);

    await tasks.updateStatus(id: prerequisite.id, status: 'completed');
    final ready = await coordinator.runNext(
      companyId: companyId,
      projectId: projectId,
    );
    expect(ready.state, CoordinationState.taskNeedsReview);
    expect(ready.task?.id, dependent.id);
    expect(requestCount, 1);
  });

  test('rejects cross-project and cyclic dependencies', () async {
    final first = await tasks.create(projectId: projectId, title: 'First');
    final second = await tasks.create(projectId: projectId, title: 'Second');
    await tasks.addDependency(taskId: second.id, dependsOnTaskId: first.id);
    await expectLater(
      tasks.addDependency(taskId: first.id, dependsOnTaskId: second.id),
      throwsA(isA<ArgumentError>()),
    );
    final otherProject = await projects.create(
      companyId: companyId,
      name: 'Mobile app',
    );
    final foreign = await tasks.create(
      projectId: otherProject.id,
      title: 'Foreign task',
    );
    await expectLater(
      tasks.addDependency(taskId: second.id, dependsOnTaskId: foreign.id),
      throwsA(isA<ArgumentError>()),
    );
  });

  test('rejects coordination for a project outside the company', () async {
    final otherCompany = await companies.create(name: 'Other company');
    final coordinator = createCoordinator();
    await expectLater(
      coordinator.runNext(companyId: otherCompany.id, projectId: projectId),
      throwsA(isA<ArgumentError>()),
    );
    expect(requestCount, 0);
  });
}
