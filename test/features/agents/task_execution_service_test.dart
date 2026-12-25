import 'dart:convert';

import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/core/security/secret_store.dart';
import 'package:astra_office/features/agents/application/task_execution_service.dart';
import 'package:astra_office/features/agents/data/local_agent_repository.dart';
import 'package:astra_office/features/agents/domain/agent.dart';
import 'package:astra_office/features/company/data/local_company_repository.dart';
import 'package:astra_office/features/projects/data/local_project_repository.dart';
import 'package:astra_office/features/settings/data/openai_compatible_client.dart';
import 'package:astra_office/features/settings/data/provider_connection_repository.dart';
import 'package:astra_office/features/tasks/data/local_task_repository.dart';
import 'package:astra_office/features/tasks/domain/task.dart';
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
  late LocalAgentRepository agents;
  late LocalProjectRepository projects;
  late LocalTaskRepository tasks;
  late ProviderConnectionRepository providers;

  setUp(() {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    secrets = _MemorySecretStore();
    companies = LocalCompanyRepository(database);
    agents = LocalAgentRepository(database);
    projects = LocalProjectRepository(database);
    tasks = LocalTaskRepository(database);
    providers = ProviderConnectionRepository(database, secrets);
  });

  tearDown(() async => database.close());

  Future<({Task task, Agent agent})> createAssignedTask() async {
    final company = await companies.create(name: 'Astra Labs');
    final project = await projects.create(
      companyId: company.id,
      name: 'Runtime test',
    );
    final connection = await providers.createOpenAiCompatible(
      displayName: 'Test provider',
      baseUrl: 'https://api.example.com/v1',
      apiKey: 'synthetic-secret',
      modelDisplayName: 'Test model',
      modelId: 'test-model',
    );
    final agent = await agents.create(
      companyId: company.id,
      name: 'Researcher',
      role: 'Research',
      instructions: 'Be concise.',
      connectionId: connection.id,
      modelProfileId: connection.modelProfileId,
    );
    final task = await tasks.create(
      projectId: project.id,
      title: 'Summarize the project',
      description: 'Produce a short summary.',
      assignedAgentId: agent.id,
    );
    return (task: task, agent: agent);
  }

  test('executes an assigned task and persists its result', () async {
    final fixture = await createAssignedTask();
    final client = OpenAiCompatibleClient(
      secretStore: secrets,
      httpClient: MockClient((request) async {
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect((body['messages'] as List).first['role'], 'system');
        expect(
          (body['messages'] as List)[1]['content'],
          contains('Summarize the project'),
        );
        return http.Response(
          jsonEncode({
            'model': 'test-model',
            'choices': [
              {
                'message': {'content': 'Project summary ready.'},
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final service = TaskExecutionService(
      database: database,
      providers: providers,
      aiClient: client,
    );

    final result = await service.execute(
      task: fixture.task,
      agent: fixture.agent,
    );

    expect(result.content, 'Project summary ready.');
    expect(
      (await tasks.getForProject(fixture.task.projectId)).single.status,
      'needs_review',
    );
    final runs = await database
        .customSelect('SELECT * FROM execution_runs')
        .get();
    expect(runs.single.read<String>('status'), 'completed');
    final messages = await database
        .customSelect('SELECT * FROM agent_messages')
        .get();
    expect(messages.single.read<String>('message_type'), 'task_result');
    expect(
      jsonDecode(messages.single.read<String>('payload_json'))['content'],
      'Project summary ready.',
    );
    await expectLater(
      service.execute(task: fixture.task, agent: fixture.agent),
      throwsA(isA<StateError>()),
    );
    expect(
      await database.customSelect('SELECT * FROM execution_runs').get(),
      hasLength(1),
    );
    client.close();
  });

  test('records provider failures and marks the task failed', () async {
    final fixture = await createAssignedTask();
    final client = OpenAiCompatibleClient(
      secretStore: secrets,
      httpClient: MockClient((_) async => http.Response('{}', 429)),
    );
    final service = TaskExecutionService(
      database: database,
      providers: providers,
      aiClient: client,
    );

    await expectLater(
      service.execute(task: fixture.task, agent: fixture.agent),
      throwsA(isA<ProviderRequestException>()),
    );

    final taskRows = await tasks.getForProject(fixture.task.projectId);
    expect(taskRows.single.status, 'failed');
    final runs = await database
        .customSelect('SELECT * FROM execution_runs')
        .get();
    expect(runs.single.read<String>('status'), 'failed');
    final messages = await database
        .customSelect('SELECT * FROM agent_messages')
        .get();
    expect(messages.single.read<String>('message_type'), 'task_error');
    final payload = jsonDecode(messages.single.read<String>('payload_json'));
    expect(payload['error'], 'Provider rate limit or quota reached.');
    client.close();
  });

  test(
    'rejects tasks without a model before creating an execution run',
    () async {
      final company = await companies.create(name: 'Astra Labs');
      final project = await projects.create(
        companyId: company.id,
        name: 'Runtime test',
      );
      final agent = await agents.create(
        companyId: company.id,
        name: 'Researcher',
        role: 'Research',
      );
      final task = await tasks.create(
        projectId: project.id,
        title: 'Unconfigured task',
        assignedAgentId: agent.id,
      );
      final client = OpenAiCompatibleClient(
        secretStore: secrets,
        httpClient: MockClient((_) async => http.Response('{}', 200)),
      );
      final service = TaskExecutionService(
        database: database,
        providers: providers,
        aiClient: client,
      );

      await expectLater(
        service.execute(task: task, agent: agent),
        throwsA(isA<StateError>()),
      );
      expect(
        await database.customSelect('SELECT * FROM execution_runs').get(),
        isEmpty,
      );
      client.close();
    },
  );
}
