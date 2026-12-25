import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/features/agents/application/agent_communication_service.dart';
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
  late LocalProjectRepository projects;
  late LocalTaskRepository tasks;
  late LocalAgentRepository agents;
  late AgentCommunicationService communication;
  late String companyId;
  late String projectId;
  late String runId;
  late String senderId;
  late String recipientId;

  setUp(() async {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    companies = LocalCompanyRepository(database);
    projects = LocalProjectRepository(database);
    tasks = LocalTaskRepository(database);
    agents = LocalAgentRepository(database);
    communication = AgentCommunicationService(database);

    final company = await companies.create(name: 'A2A test company');
    companyId = company.id;
    final project = await projects.create(
      companyId: companyId,
      name: 'Communication test',
    );
    projectId = project.id;
    final sender = await agents.create(
      companyId: companyId,
      name: 'Planner',
      role: 'Planning',
    );
    final recipient = await agents.create(
      companyId: companyId,
      name: 'Developer',
      role: 'Implementation',
    );
    senderId = sender.id;
    recipientId = recipient.id;
    runId = 'run-a2a';
    final now = DateTime.now().microsecondsSinceEpoch;
    await database.customInsert(
      '''
      INSERT INTO execution_runs (
        id, company_id, goal, status, started_at, created_at
      ) VALUES (?, ?, ?, 'running', ?, ?)
      ''',
      variables: [
        drift.Variable.withString(runId),
        drift.Variable.withString(companyId),
        drift.Variable.withString('A2A integration test'),
        drift.Variable.withInt(now),
        drift.Variable.withInt(now),
      ],
    );
  });

  tearDown(() async => database.close());

  test('sends and retrieves a typed agent-to-agent message', () async {
    final task = await tasks.create(
      projectId: projectId,
      title: 'Implement communication',
    );
    final sent = await communication.send(
      runId: runId,
      taskId: task.id,
      senderAgentId: senderId,
      recipientAgentId: recipientId,
      type: AgentMessageType.handoff,
      payload: {'instruction': 'Implement the message transport.'},
    );

    final inbox = await communication.getInbox(agentId: recipientId);
    final outbox = await communication.getOutbox(agentId: senderId);

    expect(inbox, hasLength(1));
    expect(outbox, hasLength(1));
    expect(inbox.single.id, sent.id);
    expect(inbox.single.type, AgentMessageType.handoff);
    expect(inbox.single.taskId, task.id);
    expect(
      inbox.single.payload['instruction'],
      'Implement the message transport.',
    );
    expect(outbox.single.recipientAgentId, recipientId);
  });

  test('filters inbox by execution run and enforces page size', () async {
    await communication.send(
      runId: runId,
      senderAgentId: senderId,
      recipientAgentId: recipientId,
      type: AgentMessageType.question,
      payload: {'question': 'What is the current status?'},
    );

    expect(
      await communication.getInbox(agentId: recipientId, runId: 'other-run'),
      isEmpty,
    );
    await expectLater(
      communication.getInbox(agentId: recipientId, limit: 101),
      throwsArgumentError,
    );
  });

  test(
    'rejects self-messages, empty payloads and oversized payloads',
    () async {
      await expectLater(
        communication.send(
          runId: runId,
          senderAgentId: senderId,
          recipientAgentId: senderId,
          type: AgentMessageType.question,
          payload: {'question': 'Hello'},
        ),
        throwsArgumentError,
      );
      await expectLater(
        communication.send(
          runId: runId,
          senderAgentId: senderId,
          recipientAgentId: recipientId,
          type: AgentMessageType.question,
          payload: {},
        ),
        throwsArgumentError,
      );
      await expectLater(
        communication.send(
          runId: runId,
          senderAgentId: senderId,
          recipientAgentId: recipientId,
          type: AgentMessageType.contextUpdate,
          payload: {'context': List<String>.filled(17000, 'x').join()},
        ),
        throwsArgumentError,
      );
    },
  );

  test('rejects agents or tasks outside the run company', () async {
    final otherCompany = await companies.create(name: 'External company');
    final externalAgent = await agents.create(
      companyId: otherCompany.id,
      name: 'External',
      role: 'External role',
    );
    await expectLater(
      communication.send(
        runId: runId,
        senderAgentId: senderId,
        recipientAgentId: externalAgent.id,
        type: AgentMessageType.question,
        payload: {'question': 'Cross-company access?'},
      ),
      throwsArgumentError,
    );

    final otherProject = await projects.create(
      companyId: otherCompany.id,
      name: 'External project',
    );
    final externalTask = await tasks.create(
      projectId: otherProject.id,
      title: 'External task',
    );
    await expectLater(
      communication.send(
        runId: runId,
        taskId: externalTask.id,
        senderAgentId: senderId,
        recipientAgentId: recipientId,
        type: AgentMessageType.handoff,
        payload: {'instruction': 'Must be rejected.'},
      ),
      throwsArgumentError,
    );
  });
}
