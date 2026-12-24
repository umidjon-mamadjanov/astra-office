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
  }) async {
    final normalizedTitle = title.trim();
    if (normalizedTitle.isEmpty) {
      throw ArgumentError.value(title, 'title', 'Task title cannot be empty.');
    }
    if (!priorities.contains(priority)) {
      throw ArgumentError.value(priority, 'priority', 'Unknown task priority.');
    }

    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final normalizedDescription = description.trim();

    await _database.customInsert(
      '''
      INSERT INTO tasks (
        id, project_id, title, description, status, priority,
        created_at, updated_at
      ) VALUES (?, ?, ?, ?, 'pending', ?, ?, ?)
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(projectId),
        Variable.withString(normalizedTitle),
        Variable.withString(normalizedDescription),
        Variable.withString(priority),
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
      status: 'pending',
      priority: priority,
      assignedAgentId: null,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<Task>> getForProject(String projectId) async {
    final rows = await _database
        .customSelect(
          '''
      SELECT id, project_id, title, description, status, priority,
             assigned_agent_id, created_at, updated_at
      FROM tasks
      WHERE project_id = ?
      ORDER BY created_at DESC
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

  Task _mapRow(QueryRow row) {
    return Task(
      id: row.read<String>('id'),
      projectId: row.read<String>('project_id'),
      title: row.read<String>('title'),
      description: row.read<String>('description'),
      status: row.read<String>('status'),
      priority: row.read<String>('priority'),
      assignedAgentId: row.readNullable<String>('assigned_agent_id'),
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
