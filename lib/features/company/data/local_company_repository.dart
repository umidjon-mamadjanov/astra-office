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

    await _database.customUpdate(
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
      updates: {TableUpdate.onTableName('companies')},
    );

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
    return _database
        .customSelect(
          '''
          SELECT id, name, created_at, updated_at
          FROM companies
          ORDER BY created_at ASC
          ''',
        )
        .watch()
        .map((rows) => rows.map(_mapRow).toList(growable: false));
  }

  Future<void> delete(String id) async {
    await _database.customUpdate(
      'DELETE FROM companies WHERE id = ?',
      variables: [Variable.withString(id)],
      updates: {TableUpdate.onTableName('companies')},
    );
  }

  Company _mapRow(TypedResult row) {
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
