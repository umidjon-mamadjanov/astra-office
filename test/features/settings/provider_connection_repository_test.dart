import 'package:astra_office/core/database/astra_database.dart';
import 'package:astra_office/core/security/secret_store.dart';
import 'package:astra_office/features/settings/data/provider_connection_repository.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemorySecretStore implements SecretStore {
  final values = <String, String>{};

  @override
  Future<void> write({required String key, required String value}) async {
    values[key] = value;
  }

  @override
  Future<String?> read({required String key}) async => values[key];

  @override
  Future<void> delete({required String key}) async {
    values.remove(key);
  }
}

void main() {
  late AstraDatabase database;
  late _MemorySecretStore secrets;
  late ProviderConnectionRepository repository;

  setUp(() {
    database = AstraDatabase.forTesting(NativeDatabase.memory());
    secrets = _MemorySecretStore();
    repository = ProviderConnectionRepository(database, secrets);
  });

  tearDown(() async => database.close());

  test(
    'stores API key outside SQLite and persists only its reference',
    () async {
      final connection = await repository.createOpenAiCompatible(
        displayName: 'Test provider',
        baseUrl: 'https://api.example.com/v1/',
        apiKey: 'synthetic-test-secret',
        modelDisplayName: 'Test model',
        modelId: 'test-model',
      );
      final rows = await database
          .customSelect('SELECT * FROM provider_connections')
          .get();
      final stored = await repository.getAll();

      expect(secrets.values[connection.secretRef], 'synthetic-test-secret');
      expect(rows.single.read<String>('secret_ref'), connection.secretRef);
      expect(
        rows.single.read<String>('base_url'),
        'https://api.example.com/v1',
      );
      expect(stored.single.modelId, 'test-model');
      expect(rows.single.data.values, isNot(contains('synthetic-test-secret')));
    },
  );

  test('rejects insecure URLs before storing a secret', () async {
    await expectLater(
      repository.createOpenAiCompatible(
        displayName: 'Insecure provider',
        baseUrl: 'http://api.example.com/v1',
        apiKey: 'synthetic-test-secret',
        modelDisplayName: 'Test model',
        modelId: 'test-model',
      ),
      throwsArgumentError,
    );
    expect(secrets.values, isEmpty);
  });

  test('deleting a connection removes its secret and model profile', () async {
    final connection = await repository.createOpenAiCompatible(
      displayName: 'Test provider',
      baseUrl: 'https://api.example.com/v1',
      apiKey: 'synthetic-test-secret',
      modelDisplayName: 'Test model',
      modelId: 'test-model',
    );
    await repository.delete(connection.id);

    expect(secrets.values, isEmpty);
    expect(await repository.getAll(), isEmpty);
    final models = await database
        .customSelect('SELECT * FROM model_profiles')
        .get();
    expect(models, isEmpty);
  });
}
