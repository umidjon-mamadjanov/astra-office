import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../../agents/data/local_agent_repository.dart';
import '../../agents/domain/agent.dart';
import '../../projects/data/local_project_repository.dart';
import '../../tasks/data/local_task_repository.dart';
import '../../tasks/domain/task.dart';
import 'task_execution_service.dart';

enum CoordinationState {
  taskNeedsReview,
  waitingForReview,
  blockedByDependencies,
  completed,
}

class CoordinationResult {
  const CoordinationResult({
    required this.runId,
    required this.state,
    this.task,
    this.agent,
    this.execution,
  });

  final String runId;
  final CoordinationState state;
  final Task? task;
  final Agent? agent;
  final TaskExecutionResult? execution;
}

/// Runs one assigned project task per invocation. Every AI result must be
/// reviewed and marked completed by a person before the next task is delegated.
class MultiAgentCoordinator {
  MultiAgentCoordinator({
    required AstraDatabase database,
    required LocalProjectRepository projects,
    required LocalTaskRepository tasks,
    required LocalAgentRepository agents,
    required TaskExecutionService execution,
  }) : _database = database,
       _projects = projects,
       _tasks = tasks,
       _agents = agents,
       _execution = execution;

  final AstraDatabase _database;
  final LocalProjectRepository _projects;
  final LocalTaskRepository _tasks;
  final LocalAgentRepository _agents;
  final TaskExecutionService _execution;

  static const _uuid = Uuid();
  static const int maxTasksPerProject = 5;

  Future<CoordinationResult> runNext({
    required String companyId,
    required String projectId,
  }) async {
    final projectRows = await _database
        .customSelect(
          'SELECT name FROM projects WHERE id = ? AND company_id = ?',
          variables: [
            Variable.withString(projectId),
            Variable.withString(companyId),
          ],
        )
        .get();
    if (projectRows.isEmpty) {
      throw ArgumentError('The project does not belong to this company.');
    }
    final projectName = projectRows.single.read<String>('name');
    final goal = 'Project coordination: $projectName';

    final parentRows = await _database
        .customSelect(
          '''
          SELECT id, status FROM execution_runs
          WHERE company_id = ? AND goal = ?
            AND status IN ('running', 'waiting_approval')
          ORDER BY created_at DESC LIMIT 1
          ''',
          variables: [
            Variable.withString(companyId),
            Variable.withString(goal),
          ],
        )
        .get();

    late final String runId;
    if (parentRows.isEmpty) {
      final now = DateTime.now().toUtc().microsecondsSinceEpoch;
      runId = _uuid.v4();
      await _database.customInsert(
        '''
        INSERT INTO execution_runs (
          id, company_id, goal, status, started_at, created_at
        ) VALUES (?, ?, ?, 'running', ?, ?)
        ''',
        variables: [
          Variable.withString(runId),
          Variable.withString(companyId),
          Variable.withString(goal),
          Variable.withInt(now),
          Variable.withInt(now),
        ],
      );
    } else {
      runId = parentRows.single.read<String>('id');
      final status = parentRows.single.read<String>('status');
      if (status == 'running') {
        throw StateError(
          'This project coordination is already running. '
          'Wait for it to finish before starting another step.',
        );
      }
      final claimed = await _database.customUpdate(
        '''
        UPDATE execution_runs SET status = 'running'
        WHERE id = ? AND status = 'waiting_approval'
        ''',
        variables: [Variable.withString(runId)],
      );
      if (claimed != 1) {
        throw StateError('The coordination run is no longer available.');
      }
    }

    _database.notifyUpdates({const TableUpdate('execution_runs')});

    try {
      final projectTasks = await _tasks.getForProject(projectId);
      final assignedTasks = projectTasks
          .where((task) => task.assignedAgentId != null)
          .toList(growable: false);

      if (assignedTasks.isEmpty) {
        await _finishRun(runId, 'completed');
        return CoordinationResult(
          runId: runId,
          state: CoordinationState.completed,
        );
      }
      if (assignedTasks.length > maxTasksPerProject) {
        throw StateError(
          'This coordinator supports at most $maxTasksPerProject assigned '
          'tasks per project in one workflow.',
        );
      }

      final reviewTask = assignedTasks.where(
        (task) => task.status == 'needs_review',
      );
      if (reviewTask.isNotEmpty) {
        await _finishRun(runId, 'waiting_approval');
        return CoordinationResult(
          runId: runId,
          state: CoordinationState.waitingForReview,
          task: reviewTask.first,
        );
      }

      final failedTask = assignedTasks.where(
        (task) => task.status == 'failed',
      );
      if (failedTask.isNotEmpty) {
        throw StateError(
          'Task "${failedTask.first.title}" failed. Resolve it before '
          'continuing the project workflow.',
        );
      }

      final agents = await _agents.getForCompany(companyId);
      final readyTasks = <Task>[];
      for (final task in assignedTasks) {
        if (task.status != 'assigned' && task.status != 'pending') continue;
        final dependencyRows = await _database
            .customSelect(
              '''
              SELECT COUNT(*) AS remaining
              FROM task_dependencies td
              INNER JOIN tasks dependency ON dependency.id = td.depends_on_task_id
              WHERE td.task_id = ? AND dependency.status <> 'completed'
              ''',
              variables: [Variable.withString(task.id)],
            )
            .get();
        if (dependencyRows.single.read<int>('remaining') == 0) {
          readyTasks.add(task);
        }
      }

      if (readyTasks.isEmpty) {
        final unfinished = assignedTasks.where(
          (task) =>
              task.status != 'completed' &&
              task.status != 'cancelled' &&
              task.status != 'draft',
        );
        if (unfinished.isNotEmpty) {
          await _finishRun(runId, 'waiting_approval');
          return CoordinationResult(
            runId: runId,
            state: CoordinationState.blockedByDependencies,
            task: unfinished.first,
          );
        }
        await _finishRun(runId, 'completed');
        return CoordinationResult(
          runId: runId,
          state: CoordinationState.completed,
        );
      }

      readyTasks.sort((a, b) {
        const rank = {'urgent': 0, 'high': 1, 'normal': 2, 'low': 3};
        return (rank[a.priority] ?? 2).compareTo(rank[b.priority] ?? 2);
      });
      final task = readyTasks.first;
      final matchingAgent = agents.where(
        (agent) => agent.id == task.assignedAgentId,
      );
      if (matchingAgent.isEmpty) {
        throw StateError('The task agent is no longer available.');
      }
      final agent = matchingAgent.first;

      await _recordCoordinatorMessage(
        runId: runId,
        task: task,
        agent: agent,
        type: 'coordinator_handoff',
        payload: {
          'event': 'task_delegated',
          'agent': agent.name,
          'role': agent.role,
        },
      );

      final result = await _execution.execute(task: task, agent: agent);

      await _recordCoordinatorMessage(
        runId: runId,
        task: task,
        agent: agent,
        type: 'coordinator_task_finished',
        payload: {
          'event': 'task_result_saved',
          'child_run_id': result.runId,
          'model': result.model,
          'review_required': true,
        },
      );
      await _finishRun(runId, 'waiting_approval');

      return CoordinationResult(
        runId: runId,
        state: CoordinationState.taskNeedsReview,
        task: task,
        agent: agent,
        execution: result,
      );
    } catch (_) {
      await _finishRun(runId, 'failed');
      rethrow;
    }
  }

  Future<void> _recordCoordinatorMessage({
    required String runId,
    required Task task,
    required Agent agent,
    required String type,
    required Map<String, Object?> payload,
  }) async {
    await _database.customInsert(
      '''
      INSERT INTO agent_messages (
        id, run_id, task_id, sender_agent_id, recipient_agent_id,
        message_type, payload_json, created_at
      ) VALUES (?, ?, ?, ?, NULL, ?, ?, ?)
      ''',
      variables: [
        Variable.withString(_uuid.v4()),
        Variable.withString(runId),
        Variable.withString(task.id),
        Variable.withString(agent.id),
        Variable.withString(type),
        Variable.withString(jsonEncode(payload)),
        Variable.withInt(DateTime.now().toUtc().microsecondsSinceEpoch),
      ],
    );
    _database.notifyUpdates({const TableUpdate('agent_messages')});
  }

  Future<void> _finishRun(String runId, String status) async {
    final now = DateTime.now().toUtc().microsecondsSinceEpoch;
    await _database.customUpdate(
      'UPDATE execution_runs SET status = ?, finished_at = ? WHERE id = ?',
      variables: [
        Variable.withString(status),
        Variable.withInt(now),
        Variable.withString(runId),
      ],
    );
    _database.notifyUpdates({const TableUpdate('execution_runs')});
  }
}
