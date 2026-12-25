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
