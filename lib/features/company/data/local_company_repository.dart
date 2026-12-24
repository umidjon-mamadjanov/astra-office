import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../domain/company.dart';

class LocalCompanyRepository {
  LocalCompanyRepository(this._database);

  final AstraDatabase _database;
  static const _uuid = Uuid();

  Future<Company> create({required String name}) async {
    final normalizedName = name.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Company name cannot be empty.');
    }

    final now = DateTime.now().toUtc();
    final id = _uuid.v4();

    await _database.customInsert(
      '''
      INSERT INTO companies (id, name, created_at, updated_at)
      VALUES (?, ?, ?, ?)
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(normalizedName),
        Variable.withInt(now.microsecondsSinceEpoch),
        Variable.withInt(now.microsecondsSinceEpoch),
      ],
    );
    _database.notifyUpdates({const TableUpdate('companies')});

    return Company(
      id: id,
      name: normalizedName,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<Company>> getAll() async {
    final rows = await _database.customSelect(
      '''
      SELECT id, name, created_at, updated_at
      FROM companies
      ORDER BY created_at ASC
      ''',
    ).get();

    return rows.map(_mapRow).toList(growable: false);
  }

  Stream<List<Company>> watchAll() {
    return _watchCompanies();
  }

  Stream<List<Company>> _watchCompanies() async* {
    yield await getAll();
    await for (final _ in _database.tableUpdates(
      const TableUpdateQuery.onTableName('companies'),
    )) {
      yield await getAll();
    }
  }

  Future<void> delete(String id) async {
    await _database.customUpdate(
      'DELETE FROM companies WHERE id = ?',
      variables: [Variable.withString(id)],
    );
    _database.notifyUpdates({
      const TableUpdate('companies'),
      const TableUpdate('agents'),
      const TableUpdate('projects'),
      const TableUpdate('tasks'),
      const TableUpdate('task_dependencies'),
      const TableUpdate('execution_runs'),
      const TableUpdate('agent_messages'),
      const TableUpdate('approvals'),
    });
  }

  Company _mapRow(QueryRow row) {
    return Company(
      id: row.read<String>('id'),
      name: row.read<String>('name'),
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
