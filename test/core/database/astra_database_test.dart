import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/features/agents/data/local_agent_repository.dart';
import 'package:astra_office/features/company/data/local_company_repository.dart';
import 'package:astra_office/features/projects/data/local_project_repository.dart';
import 'package:astra_office/features/tasks/data/local_task_repository.dart';
import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AstraDatabase database;
  late LocalCompanyRepository companies;
  late LocalAgentRepository agents;
  late LocalProjectRepository projects;
  late LocalTaskRepository tasks;

  setUp(() {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    companies = LocalCompanyRepository(database);
    agents = LocalAgentRepository(database);
    projects = LocalProjectRepository(database);
    tasks = LocalTaskRepository(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('persists a company and its agents', () async {
    final company = await companies.create(name: '  Astra Labs  ');
    final agent = await agents.create(
      companyId: company.id,
      name: 'Researcher',
      role: 'Research',
      instructions: '  Verify sources  ',
    );

    final storedCompanies = await companies.getAll();
    final storedAgents = await agents.getForCompany(company.id);

    expect(storedCompanies, hasLength(1));
    expect(storedCompanies.single.name, 'Astra Labs');
    expect(storedAgents, hasLength(1));
    expect(storedAgents.single.id, agent.id);
    expect(storedAgents.single.instructions, 'Verify sources');
    expect(storedAgents.single.status, 'idle');
  });

  test('assigns an enabled model profile to an agent', () async {
    final company = await companies.create(name: 'Astra Labs');
    final now = DateTime.now().microsecondsSinceEpoch;

    await database.customInsert(
      '''
      INSERT INTO provider_connections (
        id, display_name, adapter_type, base_url, secret_ref,
        enabled, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, 1, ?, ?)
      ''',
      variables: [
        drift.Variable.withString('connection-a'),
        drift.Variable.withString('Provider A'),
        drift.Variable.withString('openai_compatible'),
        drift.Variable.withString('https://provider-a.example/v1'),
        drift.Variable.withString('secret-a'),
        drift.Variable.withInt(now),
        drift.Variable.withInt(now),
      ],
    );
    await database.customInsert(
      '''
      INSERT INTO provider_connections (
        id, display_name, adapter_type, base_url, secret_ref,
        enabled, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, 1, ?, ?)
      ''',
      variables: [
        drift.Variable.withString('connection-b'),
        drift.Variable.withString('Provider B'),
        drift.Variable.withString('openai_compatible'),
        drift.Variable.withString('https://provider-b.example/v1'),
        drift.Variable.withString('secret-b'),
        drift.Variable.withInt(now),
        drift.Variable.withInt(now),
      ],
    );
    await database.customInsert(
      '''
      INSERT INTO model_profiles (
        id, connection_id, display_name, model_id,
        capabilities_json, enabled, created_at
      ) VALUES (?, ?, ?, ?, '[]', 1, ?)
      ''',
      variables: [
        drift.Variable.withString('model-a'),
        drift.Variable.withString('connection-a'),
        drift.Variable.withString('Model A'),
        drift.Variable.withString('model-a-id'),
        drift.Variable.withInt(now),
      ],
    );
    await database.customInsert(
      '''
      INSERT INTO model_profiles (
        id, connection_id, display_name, model_id,
        capabilities_json, enabled, created_at
      ) VALUES (?, ?, ?, ?, '[]', 1, ?)
      ''',
      variables: [
        drift.Variable.withString('model-b'),
        drift.Variable.withString('connection-b'),
        drift.Variable.withString('Model B'),
        drift.Variable.withString('model-b-id'),
        drift.Variable.withInt(now),
      ],
    );

    final agent = await agents.create(
      companyId: company.id,
      name: 'Researcher',
      role: 'Research',
      connectionId: 'connection-a',
      modelProfileId: 'model-a',
    );
    final stored = (await agents.getForCompany(company.id)).single;

    expect(agent.connectionId, 'connection-a');
    expect(agent.modelProfileId, 'model-a');
    expect(stored.modelProfileName, 'Model A');

    await expectLater(
      agents.create(
        companyId: company.id,
        name: 'Invalid model agent',
        role: 'Research',
        connectionId: 'connection-a',
        modelProfileId: 'model-b',
      ),
      throwsArgumentError,
    );
  });

  test('deleting a company cascades to its agents', () async {
    final company = await companies.create(name: 'Astra Labs');
    await agents.create(
      companyId: company.id,
      name: 'Planner',
      role: 'Coordinator',
    );

    await companies.delete(company.id);

    expect(await companies.getAll(), isEmpty);
    expect(await agents.getForCompany(company.id), isEmpty);
  });

  test('persists projects and tasks and updates task status', () async {
    final company = await companies.create(name: 'Astra Labs');
    final project = await projects.create(
      companyId: company.id,
      name: 'Mobile app',
      description: 'Build the first release',
    );
    final researcher = await agents.create(
      companyId: company.id,
      name: 'Researcher',
      role: 'Research',
    );
    final task = await tasks.create(
      projectId: project.id,
      title: 'Build local storage',
      priority: 'high',
      assignedAgentId: researcher.id,
    );

    await tasks.updateStatus(id: task.id, status: 'completed');
    final storedProjects = await projects.getForCompany(company.id);
    final storedTasks = await tasks.getForProject(project.id);

    expect(storedProjects.single.name, 'Mobile app');
    expect(storedTasks.single.title, 'Build local storage');
    expect(storedTasks.single.priority, 'high');
    expect(storedTasks.single.status, 'completed');
    expect(storedTasks.single.assignedAgentId, researcher.id);
    expect(storedTasks.single.assignedAgentName, 'Researcher');
  });

  test('assigning and unassigning an agent updates task state', () async {
    final company = await companies.create(name: 'Astra Labs');
    final project = await projects.create(
      companyId: company.id,
      name: 'Website',
    );
    final agent = await agents.create(
      companyId: company.id,
      name: 'Planner',
      role: 'Planning',
    );
    final task = await tasks.create(
      projectId: project.id,
      title: 'Prepare plan',
    );

    await tasks.assignAgent(taskId: task.id, agentId: agent.id);
    var stored = (await tasks.getForProject(project.id)).single;
    expect(stored.assignedAgentId, agent.id);
    expect(stored.assignedAgentName, 'Planner');

    await tasks.assignAgent(taskId: task.id, agentId: null);
    stored = (await tasks.getForProject(project.id)).single;
    expect(stored.assignedAgentId, isNull);
    expect(stored.assignedAgentName, isNull);
  });

  test('deleting a project cascades to its tasks', () async {
    final company = await companies.create(name: 'Astra Labs');
    final project = await projects.create(
      companyId: company.id,
      name: 'Website',
    );
    await tasks.create(projectId: project.id, title: 'Create homepage');

    await projects.delete(project.id);

    expect(await projects.getForCompany(company.id), isEmpty);
    expect(await tasks.getForProject(project.id), isEmpty);
  });

  test('rejects invalid project names, task titles and task states', () async {
    final company = await companies.create(name: 'Astra Labs');
    await expectLater(
      projects.create(companyId: company.id, name: '  '),
      throwsArgumentError,
    );
    final project = await projects.create(
      companyId: company.id,
      name: 'Website',
    );
    await expectLater(
      tasks.create(projectId: project.id, title: '  '),
      throwsArgumentError,
    );
    await expectLater(
      tasks.updateStatus(id: 'missing', status: 'made_up'),
      throwsArgumentError,
    );

    final otherCompany = await companies.create(name: 'Other Labs');
    final otherAgent = await agents.create(
      companyId: otherCompany.id,
      name: 'External agent',
      role: 'Not in this project',
    );
    await expectLater(
      tasks.create(
        projectId: project.id,
        title: 'Invalid assignment',
        assignedAgentId: otherAgent.id,
      ),
      throwsArgumentError,
    );
  });

  test('rejects blank company and agent names', () async {
    await expectLater(companies.create(name: '   '), throwsArgumentError);

    final company = await companies.create(name: 'Astra Labs');
    await expectLater(
      agents.create(companyId: company.id, name: '  ', role: 'Developer'),
      throwsArgumentError,
    );
  });
}
