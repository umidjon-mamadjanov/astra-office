import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/astra_database.dart';
import '../../../core/security/secret_store.dart';
import '../domain/provider_connection.dart';

class ProviderConnectionRepository {
  ProviderConnectionRepository(this._database, this._secretStore);

  final AstraDatabase _database;
  final SecretStore _secretStore;
  static const _uuid = Uuid();
  static const adapterType = 'openai_compatible';

  Future<ProviderConnection> createOpenAiCompatible({
    required String displayName,
    required String baseUrl,
    required String apiKey,
    required String modelDisplayName,
    required String modelId,
  }) async {
    final name = displayName.trim();
    final normalizedBaseUrl = baseUrl.trim();
    final normalizedModelName = modelDisplayName.trim();
    final normalizedModelId = modelId.trim();

    if (name.isEmpty) throw ArgumentError.value(displayName, 'displayName');
    if (apiKey.trim().isEmpty) throw ArgumentError.value(apiKey, 'apiKey');
    if (normalizedModelName.isEmpty || normalizedModelId.isEmpty) {
      throw ArgumentError('Model name and model ID are required.');
    }

    final uri = Uri.tryParse(normalizedBaseUrl);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw ArgumentError.value(
        baseUrl,
        'baseUrl',
        'A valid HTTPS base URL without credentials, query, or fragment is required.',
      );
    }

    final now = DateTime.now().toUtc();
    final id = _uuid.v4();
    final modelProfileId = _uuid.v4();
    final secretRef = 'astra.provider.$id.api_key';
    final canonicalBaseUrl = uri.toString().replaceFirst(RegExp(r'/$'), '');

    await _secretStore.write(key: secretRef, value: apiKey);
    try {
      await _database.transaction(() async {
        await _database.customInsert(
          '''
          INSERT INTO provider_connections (
            id, display_name, adapter_type, base_url, secret_ref,
            enabled, created_at, updated_at
          ) VALUES (?, ?, ?, ?, ?, 1, ?, ?)
          ''',
          variables: [
            Variable.withString(id),
            Variable.withString(name),
            Variable.withString(adapterType),
            Variable.withString(canonicalBaseUrl),
            Variable.withString(secretRef),
            Variable.withInt(now.microsecondsSinceEpoch),
            Variable.withInt(now.microsecondsSinceEpoch),
          ],
        );
        await _database.customInsert(
          '''
          INSERT INTO model_profiles (
            id, connection_id, display_name, model_id,
            capabilities_json, enabled, created_at
          ) VALUES (?, ?, ?, ?, '[]', 1, ?)
          ''',
          variables: [
            Variable.withString(modelProfileId),
            Variable.withString(id),
            Variable.withString(normalizedModelName),
            Variable.withString(normalizedModelId),
            Variable.withInt(now.microsecondsSinceEpoch),
          ],
        );
      });
    } catch (_) {
      await _secretStore.delete(key: secretRef);
      rethrow;
    }

    _database.notifyUpdates({
      const TableUpdate('provider_connections'),
      const TableUpdate('model_profiles'),
    });

    return ProviderConnection(
      id: id,
      displayName: name,
      adapterType: adapterType,
      baseUrl: canonicalBaseUrl,
      secretRef: secretRef,
      modelProfileId: modelProfileId,
      modelDisplayName: normalizedModelName,
      modelId: normalizedModelId,
      enabled: true,
      createdAt: now,
    );
  }

  Future<List<ProviderConnection>> getAll() async {
    final rows = await _database.customSelect('''
      SELECT pc.id, pc.display_name, pc.adapter_type, pc.base_url,
             pc.secret_ref, pc.enabled, pc.created_at,
             mp.id AS model_profile_id, mp.display_name AS model_display_name,
             mp.model_id
      FROM provider_connections pc
      LEFT JOIN model_profiles mp ON mp.connection_id = pc.id
      ORDER BY pc.created_at ASC
      ''').get();

    return rows
        .map(
          (row) => ProviderConnection(
            id: row.read<String>('id'),
            displayName: row.read<String>('display_name'),
            adapterType: row.read<String>('adapter_type'),
            baseUrl: row.read<String>('base_url'),
            secretRef: row.read<String>('secret_ref'),
            modelProfileId: row.read<String>('model_profile_id'),
            modelDisplayName: row.read<String>('model_display_name'),
            modelId: row.read<String>('model_id'),
            enabled: row.read<int>('enabled') == 1,
            createdAt: DateTime.fromMicrosecondsSinceEpoch(
              row.read<int>('created_at'),
              isUtc: true,
            ),
          ),
        )
        .toList(growable: false);
  }

  Future<void> delete(String id) async {
    final rows = await _database
        .customSelect(
          'SELECT secret_ref FROM provider_connections WHERE id = ?',
          variables: [Variable.withString(id)],
        )
        .get();
    if (rows.isEmpty) return;

    final secretRef = rows.single.read<String>('secret_ref');
    await _database.customUpdate(
      'DELETE FROM provider_connections WHERE id = ?',
      variables: [Variable.withString(id)],
    );
    await _secretStore.delete(key: secretRef);
    _database.notifyUpdates({
      const TableUpdate('provider_connections'),
      const TableUpdate('model_profiles'),
    });
  }
}
