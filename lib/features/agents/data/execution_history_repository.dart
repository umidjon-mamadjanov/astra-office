import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../core/database/astra_database.dart';

class ExecutionRunRecord {
  const ExecutionRunRecord({
    required this.id,
    required this.goal,
    required this.status,
    required this.createdAt,
    required this.startedAt,
    required this.finishedAt,
    required this.taskTitle,
    required this.agentName,
  });

  final String id;
  final String goal;
  final String status;
  final DateTime createdAt;
  final DateTime? startedAt;
  final DateTime? finishedAt;
  final String? taskTitle;
  final String? agentName;
}

class ExecutionRunMessage {
  const ExecutionRunMessage({
    required this.id,
    required this.type,
    required this.payload,
    required this.createdAt,
    required this.agentName,
    required this.taskTitle,
  });

  final String id;
  final String type;
  final Map<String, dynamic> payload;
  final DateTime createdAt;
  final String? agentName;
  final String? taskTitle;
}

class ExecutionHistoryRepository {
  ExecutionHistoryRepository(this._database);

  final AstraDatabase _database;

  Future<List<ExecutionRunRecord>> getForCompany(String companyId) async {
    final rows = await _database
        .customSelect(
          '''
      SELECT er.id, er.goal, er.status, er.created_at, er.started_at,
             er.finished_at, t.title AS task_title, a.name AS agent_name
      FROM execution_runs er
      LEFT JOIN agent_messages am
        ON am.run_id = er.id
        AND am.message_type IN ('task_result', 'task_error')
      LEFT JOIN tasks t ON t.id = am.task_id
      LEFT JOIN agents a ON a.id = am.sender_agent_id
      WHERE er.company_id = ?
      GROUP BY er.id
      ORDER BY er.created_at DESC
      LIMIT 50
      ''',
          variables: [Variable.withString(companyId)],
        )
        .get();

    return rows.map(_mapRun).toList(growable: false);
  }

  Stream<List<ExecutionRunRecord>> watchForCompany(String companyId) async* {
    yield await getForCompany(companyId);
    await for (final _ in _database.tableUpdates(
      const TableUpdateQuery.onTableName('execution_runs'),
    )) {
      yield await getForCompany(companyId);
    }
  }

  Future<List<ExecutionRunMessage>> getMessages(String runId) async {
    final rows = await _database
        .customSelect(
          '''
      SELECT am.id, am.message_type, am.payload_json, am.created_at,
             a.name AS agent_name, t.title AS task_title
      FROM agent_messages am
      LEFT JOIN agents a ON a.id = am.sender_agent_id
      LEFT JOIN tasks t ON t.id = am.task_id
      WHERE am.run_id = ?
      ORDER BY am.created_at ASC
      ''',
          variables: [Variable.withString(runId)],
        )
        .get();

    return rows.map(_mapMessage).toList(growable: false);
  }

  ExecutionRunRecord _mapRun(QueryRow row) {
    return ExecutionRunRecord(
      id: row.read<String>('id'),
      goal: row.read<String>('goal'),
      status: row.read<String>('status'),
      createdAt: _date(row.read<int>('created_at')),
      startedAt: _nullableDate(row.readNullable<int>('started_at')),
      finishedAt: _nullableDate(row.readNullable<int>('finished_at')),
      taskTitle: row.readNullable<String>('task_title'),
      agentName: row.readNullable<String>('agent_name'),
    );
  }

  ExecutionRunMessage _mapMessage(QueryRow row) {
    Map<String, dynamic> payload;
    try {
      final decoded = jsonDecode(row.read<String>('payload_json'));
      payload = decoded is Map<String, dynamic> ? decoded : const {};
    } on FormatException {
      payload = const {};
    }
    return ExecutionRunMessage(
      id: row.read<String>('id'),
      type: row.read<String>('message_type'),
      payload: payload,
      createdAt: _date(row.read<int>('created_at')),
      agentName: row.readNullable<String>('agent_name'),
      taskTitle: row.readNullable<String>('task_title'),
    );
  }

  DateTime _date(int value) =>
      DateTime.fromMicrosecondsSinceEpoch(value, isUtc: true);

  DateTime? _nullableDate(int? value) => value == null ? null : _date(value);
}
