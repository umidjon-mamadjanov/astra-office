import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../../agents/domain/agent.dart';
import '../../settings/data/openai_compatible_client.dart';
import '../../settings/data/provider_connection_repository.dart';
import '../../tasks/domain/task.dart';

class TaskExecutionResult {
  const TaskExecutionResult({
    required this.runId,
    required this.content,
    required this.model,
  });

  final String runId;
  final String content;
  final String model;
}

class TaskExecutionService {
  TaskExecutionService({
    required AstraDatabase database,
    required ProviderConnectionRepository providers,
    required OpenAiCompatibleClient aiClient,
  }) : _database = database,
       _providers = providers,
       _aiClient = aiClient;

  final AstraDatabase _database;
  final ProviderConnectionRepository _providers;
  final OpenAiCompatibleClient _aiClient;
  static const _uuid = Uuid();

  Future<TaskExecutionResult> execute({
    required Task task,
    required Agent agent,
  }) async {
    if (task.assignedAgentId != agent.id) {
      throw ArgumentError('The task must be assigned to the selected agent.');
    }
    if (task.status != 'assigned' && task.status != 'pending') {
      throw StateError('Only pending or assigned tasks can be executed.');
    }
    if (agent.connectionId == null || agent.modelProfileId == null) {
      throw StateError('Assign an enabled model to this agent first.');
    }

    final projectRows = await _database
        .customSelect(
          'SELECT company_id FROM projects WHERE id = ?',
          variables: [Variable.withString(task.projectId)],
        )
        .get();
    if (projectRows.isEmpty ||
        projectRows.single.read<String>('company_id') != agent.companyId) {
      throw ArgumentError(
        'The agent and task must belong to the same company.',
      );
    }

    final available = await _providers.getAll();
    final matches = available.where(
      (item) =>
          item.id == agent.connectionId &&
          item.modelProfileId == agent.modelProfileId &&
          item.enabled,
    );
    if (matches.isEmpty) {
      throw StateError(
        'The agent model connection is unavailable or disabled.',
      );
    }
    final connection = matches.first;

    final runId = _uuid.v4();
    final startedAt = DateTime.now().toUtc();
    await _database.transaction(() async {
      await _database.customInsert(
        '''
        INSERT INTO execution_runs (
          id, company_id, goal, status, started_at, created_at
        ) VALUES (?, ?, ?, 'running', ?, ?)
        ''',
        variables: [
          Variable.withString(runId),
          Variable.withString(agent.companyId),
          Variable.withString(task.title),
          Variable.withInt(startedAt.microsecondsSinceEpoch),
          Variable.withInt(startedAt.microsecondsSinceEpoch),
        ],
      );
      final updatedTasks = await _database.customUpdate(
        '''
        UPDATE tasks SET status = 'running', updated_at = ?
        WHERE id = ? AND status IN ('pending', 'assigned')
        ''',
        variables: [
          Variable.withInt(startedAt.microsecondsSinceEpoch),
          Variable.withString(task.id),
        ],
      );
      if (updatedTasks != 1) {
        throw StateError('The task is no longer available for execution.');
      }
    });
    _database.notifyUpdates({
      const TableUpdate('execution_runs'),
      const TableUpdate('tasks'),
    });

    try {
      final completion = await _aiClient.complete(
        connection: connection,
        messages: [
          AiMessage(
            role: 'system',
            content:
                'You are an agent in Astra Office. Your role is: ${agent.role}. '
                'Follow these instructions: ${agent.instructions}. '
                'Work only on the task provided. Do not claim actions you did not perform. '
                'Return a clear, self-contained result.',
          ),
          AiMessage(
            role: 'user',
            content: 'Task: ${task.title}\n\nDescription: ${task.description}',
          ),
        ],
        temperature: 0.2,
        maxTokens: 1024,
      );

      final finishedAt = DateTime.now().toUtc();
      await _database.transaction(() async {
        await _database.customInsert(
          '''
          INSERT INTO agent_messages (
            id, run_id, task_id, sender_agent_id, recipient_agent_id,
            message_type, payload_json, created_at
          ) VALUES (?, ?, ?, ?, NULL, 'task_result', ?, ?)
          ''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withString(runId),
            Variable.withString(task.id),
            Variable.withString(agent.id),
            Variable.withString(
              jsonEncode({
                'content': completion.content,
                'model': completion.model,
                'prompt_tokens': completion.promptTokens,
                'completion_tokens': completion.completionTokens,
              }),
            ),
            Variable.withInt(finishedAt.microsecondsSinceEpoch),
          ],
        );
        await _database.customUpdate(
          "UPDATE tasks SET status = 'needs_review', updated_at = ? WHERE id = ?",
          variables: [
            Variable.withInt(finishedAt.microsecondsSinceEpoch),
            Variable.withString(task.id),
          ],
        );
        await _database.customUpdate(
          "UPDATE execution_runs SET status = 'completed', finished_at = ? WHERE id = ?",
          variables: [
            Variable.withInt(finishedAt.microsecondsSinceEpoch),
            Variable.withString(runId),
          ],
        );
      });
      _database.notifyUpdates({
        const TableUpdate('agent_messages'),
        const TableUpdate('tasks'),
        const TableUpdate('execution_runs'),
      });

      return TaskExecutionResult(
        runId: runId,
        content: completion.content,
        model: completion.model,
      );
    } catch (error) {
      final finishedAt = DateTime.now().toUtc();
      final safeMessage = error is ProviderRequestException
          ? error.message
          : 'Task execution failed. Check the provider configuration and try again.';
      await _database.transaction(() async {
        await _database.customInsert(
          '''
          INSERT INTO agent_messages (
            id, run_id, task_id, sender_agent_id, recipient_agent_id,
            message_type, payload_json, created_at
          ) VALUES (?, ?, ?, ?, NULL, 'task_error', ?, ?)
          ''',
          variables: [
            Variable.withString(_uuid.v4()),
            Variable.withString(runId),
            Variable.withString(task.id),
            Variable.withString(agent.id),
            Variable.withString(jsonEncode({'error': safeMessage})),
            Variable.withInt(finishedAt.microsecondsSinceEpoch),
          ],
        );
        await _database.customUpdate(
          "UPDATE tasks SET status = 'failed', updated_at = ? WHERE id = ?",
          variables: [
            Variable.withInt(finishedAt.microsecondsSinceEpoch),
            Variable.withString(task.id),
          ],
        );
        await _database.customUpdate(
          "UPDATE execution_runs SET status = 'failed', finished_at = ? WHERE id = ?",
          variables: [
            Variable.withInt(finishedAt.microsecondsSinceEpoch),
            Variable.withString(runId),
          ],
        );
      });
      _database.notifyUpdates({
        const TableUpdate('agent_messages'),
        const TableUpdate('tasks'),
        const TableUpdate('execution_runs'),
      });
      rethrow;
    }
  }
}
