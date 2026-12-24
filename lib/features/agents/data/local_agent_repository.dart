import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../domain/agent.dart';

class LocalAgentRepository {
  LocalAgentRepository(this._database);

  final AstraDatabase _database;
  static const _uuid = Uuid();

  Future<Agent> create({
    required String companyId,
    required String name,
    required String role,
    String instructions = '',
  }) async {
    final normalizedName = name.trim();
    final normalizedRole = role.trim();
    if (normalizedName.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Agent name cannot be empty.');
    }
    if (normalizedRole.isEmpty) {
      throw ArgumentError.value(role, 'role', 'Agent role cannot be empty.');
    }

    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final normalizedInstructions = instructions.trim();

    await _database.customUpdate(
      '''
      INSERT INTO agents (
        id, company_id, name, role, instructions, status,
        created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, 'idle', ?, ?)
      ''',
      variables: [
        Variable.withString(id),
        Variable.withString(companyId),
        Variable.withString(normalizedName),
        Variable.withString(normalizedRole),
        Variable.withString(normalizedInstructions),
        Variable.withInt(now.microsecondsSinceEpoch),
        Variable.withInt(now.microsecondsSinceEpoch),
      ],
      updates: {TableUpdate.onTableName('agents')},
    );

    return Agent(
      id: id,
      companyId: companyId,
      name: normalizedName,
      role: normalizedRole,
      instructions: normalizedInstructions,
      status: 'idle',
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<List<Agent>> getForCompany(String companyId) async {
    final rows = await _database.customSelect(
      '''
      SELECT id, company_id, name, role, instructions, status,
             created_at, updated_at
      FROM agents
      WHERE company_id = ?
      ORDER BY created_at ASC
      ''',
      variables: [Variable.withString(companyId)],
    ).get();

    return rows.map(_mapRow).toList(growable: false);
  }

  Stream<List<Agent>> watchForCompany(String companyId) {
    return _database
        .customSelect(
          '''
          SELECT id, company_id, name, role, instructions, status,
                 created_at, updated_at
          FROM agents
          WHERE company_id = ?
          ORDER BY created_at ASC
          ''',
          variables: [Variable.withString(companyId)],
          readsFrom: {TableUpdate.onTableName('agents')},
        )
        .watch()
        .map((rows) => rows.map(_mapRow).toList(growable: false));
  }

  Future<void> delete(String id) async {
    await _database.customUpdate(
      'DELETE FROM agents WHERE id = ?',
      variables: [Variable.withString(id)],
      updates: {TableUpdate.onTableName('agents')},
    );
  }

  Agent _mapRow(TypedResult row) {
    return Agent(
      id: row.read<String>('id'),
      companyId: row.read<String>('company_id'),
      name: row.read<String>('name'),
      role: row.read<String>('role'),
      instructions: row.read<String>('instructions'),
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
