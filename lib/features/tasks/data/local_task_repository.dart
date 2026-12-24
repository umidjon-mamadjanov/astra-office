import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../domain/task.dart';

class LocalTaskRepository {
  LocalTaskRepository(this._database);

  final AstraDatabase _database;
  static const _uuid = Uuid();

  static const statuses = <String>{
    'draft',
    'pending',
    'assigned',
    'running',
    'blocked',
    'needs_review',
    'completed',
    'failed',
    'cancelled',
  };

  static const priorities = <String>{'low', 'normal', 'high', 'urgent'};

  Future<Task> create({
    required String projectId,
    required String title,
    String description = '',
    String priority = 'normal',
    String? assignedAgentId,
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    if (!priorities.contains(priority)) {
      throw ArgumentError.value(priority, 'priority', 'Unknown task priority.');
    }
    if (assignedAgentId != null) {
      await _validateAgentAssignment(projectId, assignedAgentId);
    }

    final initialStatus = assignedAgentId == null ? 'pending' : 'assigned';
    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final normalizedDescription = description.trim();

    await _database.customInsert(
      '''
      INSERT INTO tasks (
        id, project_id, title, description, status, priority,
        assigned_agent_id, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(projectId),
        Variable.withString(normalizedTitle),
        Variable.withString(normalizedDescription),
        Variable.withString(initialStatus),
        Variable.withString(priority),
        if (assignedAgentId == null)
          const Variable<String>(null)
        else
          Variable.withString(assignedAgentId),
        Variable.withInt(now.microsecondsSinceEpoch),
        Variable.withInt(now.microsecondsSinceEpoch),
      ],
    );
    _database.notifyUpdates({const TableUpdate('tasks')});

    return Task(
      id: id,
      projectId: projectId,
      title: normalizedTitle,
      description: normalizedDescription,
      status: initialStatus,
      priority: priority,
      assignedAgentId: assignedAgentId,
      assignedAgentName: null,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<Task>> getForProject(String projectId) async {
    final rows = await _database
        .customSelect(
          '''
      SELECT t.id, t.project_id, t.title, t.description, t.status, t.priority,
             t.assigned_agent_id, a.name AS assigned_agent_name,
             t.created_at, t.updated_at
      FROM tasks t
      LEFT JOIN agents a ON a.id = t.assigned_agent_id
      WHERE t.project_id = ?
      ORDER BY t.created_at DESC
      ''',
          variables: [Variable.withString(projectId)],
        )
        .get();

    return rows.map(_mapRow).toList(growable: false);
  }

  Stream<List<Task>> watchForProject(String projectId) async* {
    yield await getForProject(projectId);
    await for (final _ in _database.tableUpdates(
      const TableUpdateQuery.onTableName('tasks'),
    )) {
      yield await getForProject(projectId);
    }
  }

  Future<void> updateStatus({
    required String id,
    required String status,
  }) async {
    if (!statuses.contains(status)) {
      throw ArgumentError.value(status, 'status', 'Unknown task status.');
    }

    await _database.customUpdate(
      '''
      UPDATE tasks
      SET status = ?, updated_at = ?
      WHERE id = ?
      ''',
      variables: [
        Variable.withString(status),
        Variable.withInt(DateTime.now().toUtc().microsecondsSinceEpoch),
        Variable.withString(id),
      ],
    );
    _database.notifyUpdates({const TableUpdate('tasks')});
  }

  Future<void> assignAgent({
    required String taskId,
    required String? agentId,
  }) async {
    if (agentId != null) {
      final rows = await _database
          .customSelect(
            '''
        SELECT 1
        FROM tasks t
        INNER JOIN projects p ON p.id = t.project_id
        INNER JOIN agents a ON a.company_id = p.company_id
        WHERE t.id = ? AND a.id = ?
        LIMIT 1
        ''',
            variables: [
              Variable.withString(taskId),
              Variable.withString(agentId),
            ],
          )
          .get();
      if (rows.isEmpty) {
        throw ArgumentError.value(
          agentId,
          'agentId',
          'Agent must belong to the task company.',
        );
      }
    }

    await _database.customUpdate(
      '''
      UPDATE tasks
      SET assigned_agent_id = ?, updated_at = ?
      WHERE id = ?
      ''',
      variables: [
        if (agentId == null)
          const Variable<String>(null)
        else
          Variable.withString(agentId),
        Variable.withInt(DateTime.now().toUtc().microsecondsSinceEpoch),
        Variable.withString(taskId),
      ],
    );
    _database.notifyUpdates({const TableUpdate('tasks')});
  }

  Future<void> delete(String id) async {
    await _database.customUpdate(
      'DELETE FROM tasks WHERE id = ?',
      variables: [Variable.withString(id)],
    );
    _database.notifyUpdates({
      const TableUpdate('tasks'),
      const TableUpdate('task_dependencies'),
    });
  }

  Future<void> _validateAgentAssignment(
    String projectId,
    String agentId,
  ) async {
    final rows = await _database
        .customSelect(
          '''
      SELECT 1
      FROM projects p
      INNER JOIN agents a ON a.company_id = p.company_id
      WHERE p.id = ? AND a.id = ?
      LIMIT 1
      ''',
          variables: [
            Variable.withString(projectId),
            Variable.withString(agentId),
          ],
        )
        .get();
    if (rows.isEmpty) {
      throw ArgumentError.value(
        agentId,
        'assignedAgentId',
        'Agent must belong to the project company.',
      );
    }
  }

  Task _mapRow(QueryRow row) {
    return Task(
      id: row.read<String>('id'),
      projectId: row.read<String>('project_id'),
      title: row.read<String>('title'),
      description: row.read<String>('description'),
      status: row.read<String>('status'),
      priority: row.read<String>('priority'),
      assignedAgentId: row.readNullable<String>('assigned_agent_id'),
      assignedAgentName: row.readNullable<String>('assigned_agent_name'),
      createdAt: DateTime.fromMicrosecondsSinceEpoch(
        row.read<int>('created_at'),
        isUtc: true,
      ),
      updatedAt: DateTime.fromMicrosecondsSinceEpoch(
        row.read<int>('updated_at'),
        isUtc: true,
      ),
    );
  }
}
