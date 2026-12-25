import 'dart:convert';

import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/features/agents/data/execution_history_repository.dart';
import 'package:astra_office/features/agents/data/local_agent_repository.dart';
import 'package:astra_office/features/company/data/local_company_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AstraDatabase database;
  late ExecutionHistoryRepository history;
  late LocalCompanyRepository companies;
  late LocalAgentRepository agents;

  setUp(() {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    history = ExecutionHistoryRepository(database);
    companies = LocalCompanyRepository(database);
    agents = LocalAgentRepository(database);
  });

  tearDown(() async => database.close());

  test('lists company runs and reads persisted result details', () async {
    final company = await companies.create(name: 'History test');
    final agent = await agents.create(
      companyId: company.id,
      name: 'Researcher',
      role: 'Research',
    );
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await database.customInsert(
      '''
      INSERT INTO execution_runs (
        id, company_id, goal, status, started_at, finished_at, created_at
      ) VALUES ('run-1', ?, 'Prepare a report', 'completed', ?, ?, ?)
      ''',
      variables: [
        Variable.withString(company.id),
        Variable.withInt(now - 1000),
        Variable.withInt(now),
        Variable.withInt(now - 1000),
      ],
    );
    await database.customInsert(
      '''
      INSERT INTO agent_messages (
        id, run_id, task_id, sender_agent_id, recipient_agent_id,
        message_type, payload_json, created_at
      ) VALUES ('message-1', 'run-1', NULL, ?, NULL, 'task_result', ?, ?)
      ''',
      variables: [
        Variable.withString(agent.id),
        Variable.withString(
          jsonEncode({
            'content': 'Report complete.',
            'model': 'test-model',
            'prompt_tokens': 12,
            'completion_tokens': 20,
          }),
        ),
        Variable.withInt(now),
      ],
    );

    final runs = await history.getForCompany(company.id);
    expect(runs, hasLength(1));
    expect(runs.single.goal, 'Prepare a report');
    expect(runs.single.status, 'completed');
    expect(runs.single.agentName, 'Researcher');

    final messages = await history.getMessages('run-1');
    expect(messages, hasLength(1));
    expect(messages.single.payload['content'], 'Report complete.');
    expect(messages.single.payload['model'], 'test-model');
  });

  test('does not expose another company execution runs', () async {
    final companyA = await companies.create(name: 'Company A');
    final companyB = await companies.create(name: 'Company B');
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await database.customInsert(
      '''
      INSERT INTO execution_runs (
        id, company_id, goal, status, created_at
      ) VALUES ('private-run', ?, 'Private goal', 'completed', ?)
      ''',
      variables: [
        Variable.withString(companyA.id),
        Variable.withInt(now),
      ],
    );

    expect(await history.getForCompany(companyB.id), isEmpty);
  });
}
