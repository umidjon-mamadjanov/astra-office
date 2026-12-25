import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../domain/project.dart';

class LocalProjectRepository {
  LocalProjectRepository(this._database);

  final AstraDatabase _database;
  static const _uuid = Uuid();

  Future<Project> create({
    required String companyId,
    required String name,
    String description = '',
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Project name cannot be empty.');
    }

    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final normalizedDescription = description.trim();

    await _database.customInsert(
      '''
      INSERT INTO projects (
        id, company_id, name, description, status, created_at, updated_at
      ) VALUES (?, ?, ?, ?, 'active', ?, ?)
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(companyId),
        Variable.withString(normalizedName),
        Variable.withString(normalizedDescription),
        Variable.withInt(now.microsecondsSinceEpoch),
        Variable.withInt(now.microsecondsSinceEpoch),
      ],
    );
    _database.notifyUpdates({const TableUpdate('projects')});

    return Project(
      id: id,
      companyId: companyId,
      name: normalizedName,
      description: normalizedDescription,
      status: 'active',
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<Project>> getForCompany(String companyId) async {
    final rows = await _database
        .customSelect(
          '''
      SELECT id, company_id, name, description, status, created_at, updated_at
      FROM projects
      WHERE company_id = ?
      ORDER BY created_at ASC
      ''',
          variables: [Variable.withString(companyId)],
        )
        .get();

    return rows.map(_mapRow).toList(growable: false);
  }

  Stream<List<Project>> watchForCompany(String companyId) async* {
    yield await getForCompany(companyId);
    await for (final _ in _database.tableUpdates(
      const TableUpdateQuery.onTableName('projects'),
    )) {
      yield await getForCompany(companyId);
    }
  }

  Future<void> delete(String id) async {
    await _database.customUpdate(
      'DELETE FROM projects WHERE id = ?',
      variables: [Variable.withString(id)],
    );
    _database.notifyUpdates({
      const TableUpdate('projects'),
      const TableUpdate('tasks'),
      const TableUpdate('task_dependencies'),
    });
  }

  Project _mapRow(QueryRow row) {
    return Project(
      id: row.read<String>('id'),
      companyId: row.read<String>('company_id'),
      name: row.read<String>('name'),
      description: row.read<String>('description'),
      status: row.read<String>('status'),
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
