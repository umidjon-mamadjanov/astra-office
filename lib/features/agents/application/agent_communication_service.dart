import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';

enum AgentMessageType {
  handoff,
  question,
  response,
  contextUpdate,
  result,
  error,
}

extension AgentMessageTypeValue on AgentMessageType {
  String get value => switch (this) {
    AgentMessageType.handoff => 'handoff',
    AgentMessageType.question => 'question',
    AgentMessageType.response => 'response',
    AgentMessageType.contextUpdate => 'context_update',
    AgentMessageType.result => 'result',
    AgentMessageType.error => 'error',
  };
}

class AgentMessage {
  const AgentMessage({
    required this.id,
    required this.runId,
    required this.senderAgentId,
    required this.recipientAgentId,
    required this.type,
    required this.payload,
    required this.createdAt,
    this.taskId,
  });

  final String id;
  final String runId;
  final String? taskId;
  final String senderAgentId;
  final String recipientAgentId;
  final AgentMessageType type;
  final Map<String, Object?> payload;
  final DateTime createdAt;
}

class AgentCommunicationService {
  AgentCommunicationService(this._database);

  final AstraDatabase _database;
  static const _uuid = Uuid();
  static const int maxPayloadBytes = 16 * 1024;
  static const int maxPageSize = 100;

  Future<AgentMessage> send({
    required String runId,
    required String senderAgentId,
    required String recipientAgentId,
    required AgentMessageType type,
    required Map<String, Object?> payload,
    String? taskId,
  }) async {
    if (senderAgentId == recipientAgentId) {
      throw ArgumentError('An agent cannot send a message to itself.');
    }
    if (payload.isEmpty) {
      throw ArgumentError.value(payload, 'payload', 'Payload cannot be empty.');
    }

    final encodedPayload = jsonEncode(payload);
    if (utf8.encode(encodedPayload).length > maxPayloadBytes) {
      throw ArgumentError.value(
        payload,
        'payload',
        'Message payload exceeds $maxPayloadBytes bytes.',
      );
    }

    final participants = await _database
        .customSelect(
          '''
          SELECT r.company_id AS run_company_id,
                 sender.company_id AS sender_company_id,
                 recipient.company_id AS recipient_company_id
          FROM execution_runs r
          INNER JOIN agents sender ON sender.id = ?
          INNER JOIN agents recipient ON recipient.id = ?
          WHERE r.id = ?
          ''',
          variables: [
            Variable.withString(senderAgentId),
            Variable.withString(recipientAgentId),
            Variable.withString(runId),
          ],
        )
        .get();

    if (participants.isEmpty) {
      throw ArgumentError(
        'The run or one of the participating agents is unavailable.',
      );
    }
    final row = participants.single;
    final companyId = row.read<String>('run_company_id');
    if (row.read<String>('sender_company_id') != companyId ||
        row.read<String>('recipient_company_id') != companyId) {
      throw ArgumentError('Both agents must belong to the run company.');
    }

    if (taskId != null) {
      final taskRows = await _database
          .customSelect(
            '''
            SELECT p.company_id
            FROM tasks t
            INNER JOIN projects p ON p.id = t.project_id
            WHERE t.id = ?
            ''',
            variables: [Variable.withString(taskId)],
          )
          .get();
      if (taskRows.isEmpty ||
          taskRows.single.read<String>('company_id') != companyId) {
        throw ArgumentError('The task must belong to the run company.');
      }
    }

    final id = _uuid.v4();
    final now = DateTime.now().toUtc();
    await _database.customInsert(
      '''
      INSERT INTO agent_messages (
        id, run_id, task_id, sender_agent_id, recipient_agent_id,
        message_type, payload_json, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(runId),
        if (taskId == null)
          const Variable<String>(null)
        else
          Variable.withString(taskId),
        Variable.withString(senderAgentId),
        Variable.withString(recipientAgentId),
        Variable.withString(type.value),
        Variable.withString(encodedPayload),
        Variable.withInt(now.microsecondsSinceEpoch),
      ],
    );
    _database.notifyUpdates({const TableUpdate('agent_messages')});

    return AgentMessage(
      id: id,
      runId: runId,
      taskId: taskId,
      senderAgentId: senderAgentId,
      recipientAgentId: recipientAgentId,
      type: type,
      payload: Map<String, Object?>.unmodifiable(payload),
      createdAt: now,
    );
  }

  Future<List<AgentMessage>> getInbox({
    required String agentId,
    String? runId,
    int limit = 50,
  }) => _getMessages(
    agentId: agentId,
    runId: runId,
    limit: limit,
    direction: 'recipient_agent_id',
  );

  Future<List<AgentMessage>> getOutbox({
    required String agentId,
    String? runId,
    int limit = 50,
  }) => _getMessages(
    agentId: agentId,
    runId: runId,
    limit: limit,
    direction: 'sender_agent_id',
  );

  Future<List<AgentMessage>> _getMessages({
    required String agentId,
    required String direction,
    required int limit,
    String? runId,
  }) async {
    if (limit < 1 || limit > maxPageSize) {
      throw ArgumentError.value(
        limit,
        'limit',
        'Limit must be between 1 and $maxPageSize.',
      );
    }

    final rows = await _database
        .customSelect(
          '''
      SELECT id, run_id, task_id, sender_agent_id, recipient_agent_id,
             message_type, payload_json, created_at
      FROM agent_messages
      WHERE $direction = ?
        AND (? IS NULL OR run_id = ?)
      ORDER BY created_at DESC, id DESC
      LIMIT ?
      ''',
          variables: [
            Variable.withString(agentId),
            if (runId == null)
              const Variable<String>(null)
            else
              Variable.withString(runId),
            if (runId == null)
              const Variable<String>(null)
            else
              Variable.withString(runId),
            Variable.withInt(limit),
          ],
        )
        .get();

    return rows.map(_mapRow).toList(growable: false);
  }

  AgentMessage _mapRow(QueryRow row) {
    final decoded = jsonDecode(row.read<String>('payload_json'));
    if (decoded is! Map<String, dynamic>) {
      throw StateError('Stored agent message payload is not a JSON object.');
    }
    final type = AgentMessageType.values.firstWhere(
      (value) => value.value == row.read<String>('message_type'),
      orElse: () => throw StateError('Unknown stored agent message type.'),
    );
    return AgentMessage(
      id: row.read<String>('id'),
      runId: row.read<String>('run_id'),
      taskId: row.readNullable<String>('task_id'),
      senderAgentId: row.read<String>('sender_agent_id'),
      recipientAgentId: row.read<String>('recipient_agent_id'),
      type: type,
      payload: Map<String, Object?>.unmodifiable(decoded),
      createdAt: DateTime.fromMicrosecondsSinceEpoch(
        row.read<int>('created_at'),
        isUtc: true,
      ),
    );
  }
}
