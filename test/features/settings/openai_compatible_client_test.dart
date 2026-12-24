import 'dart:convert';

import 'package:astra_office/core/security/secret_store.dart';
import 'package:astra_office/features/settings/data/openai_compatible_client.dart';
import 'package:astra_office/features/settings/domain/provider_connection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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

ProviderConnection _connection({
  String baseUrl = 'https://api.example.com/v1',
}) {
  return ProviderConnection(
    id: 'connection-id',
    displayName: 'Test provider',
    adapterType: 'openai_compatible',
    baseUrl: baseUrl,
    secretRef: 'secret-ref',
    modelProfileId: 'model-profile-id',
    modelDisplayName: 'Test model',
    modelId: 'test-model',
    enabled: true,
    createdAt: DateTime.utc(2026),
  );
}

void main() {
  late _MemorySecretStore secrets;

  setUp(() {
    secrets = _MemorySecretStore()..values['secret-ref'] = 'synthetic-secret';
  });

  test('sends an authenticated chat completion request', () async {
    var requestReceived = false;
    final client = OpenAiCompatibleClient(
      secretStore: secrets,
      httpClient: MockClient((request) async {
        requestReceived = true;
        expect(request.method, 'POST');
        expect(
          request.url,
          Uri.parse('https://api.example.com/v1/chat/completions'),
        );
        expect(request.headers['authorization'], 'Bearer synthetic-secret');
        final body = jsonDecode(request.body) as Map<String, dynamic>;
        expect(body['model'], 'test-model');
        expect(body['messages'], [
          {'role': 'user', 'content': 'Reply with pong.'},
        ]);
        return http.Response(
          jsonEncode({
            'model': 'test-model',
            'choices': [
              {
                'message': {'role': 'assistant', 'content': 'pong'},
              },
            ],
            'usage': {'prompt_tokens': 4, 'completion_tokens': 2},
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    final result = await client.complete(
      connection: _connection(),
      messages: const [AiMessage(role: 'user', content: 'Reply with pong.')],
    );

    expect(requestReceived, isTrue);
    expect(result.content, 'pong');
    expect(result.model, 'test-model');
    expect(result.promptTokens, 4);
    expect(result.completionTokens, 2);
    client.close();
  });

  test('does not send a request when the credential is missing', () async {
    secrets.values.clear();
    var requestSent = false;
    final client = OpenAiCompatibleClient(
      secretStore: secrets,
      httpClient: MockClient((_) async {
        requestSent = true;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      client.complete(
        connection: _connection(),
        messages: const [AiMessage(role: 'user', content: 'Hello')],
      ),
      throwsA(isA<ProviderRequestException>()),
    );
    expect(requestSent, isFalse);
    client.close();
  });

  test('maps provider authentication and quota errors safely', () async {
    for (final status in [401, 429]) {
      final client = OpenAiCompatibleClient(
        secretStore: secrets,
        httpClient: MockClient(
          (_) async => http.Response('private body', status),
        ),
      );

      await expectLater(
        client.complete(
          connection: _connection(),
          messages: const [AiMessage(role: 'user', content: 'Hello')],
        ),
        throwsA(
          isA<ProviderRequestException>().having(
            (error) => error.statusCode,
            'statusCode',
            status,
          ),
        ),
      );
      client.close();
    }
  });

  test('rejects non-HTTPS endpoints and invalid request parameters', () async {
    final client = OpenAiCompatibleClient(
      secretStore: secrets,
      httpClient: MockClient((_) async => http.Response('{}', 200)),
    );

    await expectLater(
      client.complete(
        connection: _connection(baseUrl: 'http://api.example.com/v1'),
        messages: const [AiMessage(role: 'user', content: 'Hello')],
      ),
      throwsA(isA<ProviderRequestException>()),
    );
    await expectLater(
      client.complete(
        connection: _connection(),
        messages: const [AiMessage(role: 'user', content: 'Hello')],
        temperature: 3,
      ),
      throwsA(isA<ProviderRequestException>()),
    );
    client.close();
  });
}
