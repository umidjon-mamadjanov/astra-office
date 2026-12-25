import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/security/secret_store.dart';
import '../domain/provider_connection.dart';

class AiMessage {
  const AiMessage({required this.role, required this.content});

  final String role;
  final String content;

  Map<String, String> toJson() => {'role': role, 'content': content};
}

class AiCompletion {
  const AiCompletion({
    required this.content,
    required this.model,
    this.promptTokens,
    this.completionTokens,
  });

  final String content;
  final String model;
  final int? promptTokens;
  final int? completionTokens;
}

class ProviderRequestException implements Exception {
  const ProviderRequestException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class OpenAiCompatibleClient {
  OpenAiCompatibleClient({
    required SecretStore secretStore,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 45),
  }) : _secretStore = secretStore,
       _httpClient = httpClient ?? http.Client(),
       _ownsClient = httpClient == null;

  final SecretStore _secretStore;
  final http.Client _httpClient;
  final bool _ownsClient;
  final Duration timeout;

  Future<AiCompletion> complete({
    required ProviderConnection connection,
    required List<AiMessage> messages,
    double? temperature,
    int? maxTokens,
  }) async {
    if (messages.isEmpty) {
      throw const ProviderRequestException('At least one message is required.');
    }
    if (maxTokens != null && maxTokens <= 0) {
      throw const ProviderRequestException('maxTokens must be positive.');
    }
    if (temperature != null && (temperature < 0 || temperature > 2)) {
      throw const ProviderRequestException(
        'temperature must be between 0 and 2.',
      );
    }

    final baseUri = Uri.tryParse(connection.baseUrl);
    if (baseUri == null ||
        baseUri.scheme != 'https' ||
        baseUri.host.isEmpty ||
        baseUri.userInfo.isNotEmpty ||
        baseUri.hasQuery ||
        baseUri.hasFragment) {
      throw const ProviderRequestException(
        'The provider must use a valid HTTPS base URL.',
      );
    }

    final apiKey = await _secretStore.read(key: connection.secretRef);
    if (apiKey == null || apiKey.isEmpty) {
      throw const ProviderRequestException(
        'The API credential is missing. Reconnect this provider.',
      );
    }

    final basePath = baseUri.path.replaceFirst(RegExp(r'/$'), '');
    final endpoint = baseUri.replace(
      path: '$basePath/chat/completions',
      query: null,
      fragment: null,
    );

    final payload = <String, dynamic>{
      'model': connection.modelId,
      'messages': messages.map((message) => message.toJson()).toList(),
    };
    if (temperature != null) payload['temperature'] = temperature;
    if (maxTokens != null) payload['max_tokens'] = maxTokens;

    late final http.Response response;
    try {
      response = await _httpClient
          .post(
            endpoint,
            headers: {
              'Authorization': 'Bearer $apiKey',
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload),
          )
          .timeout(timeout);
    } on ProviderRequestException {
      rethrow;
    } catch (_) {
      throw const ProviderRequestException(
        'The provider request failed or timed out. Check the endpoint and network.',
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ProviderRequestException(
        _messageForStatus(response.statusCode),
        statusCode: response.statusCode,
      );
    }

    final dynamic decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ProviderRequestException(
        'The provider returned invalid JSON.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const ProviderRequestException(
        'The provider returned an unsupported response format.',
      );
    }

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const ProviderRequestException(
        'The provider response does not contain a completion.',
      );
    }

    final choice = choices.first as Map;
    final message = choice['message'];
    if (message is! Map || message['content'] is! String) {
      throw const ProviderRequestException(
        'The provider returned an unsupported message format.',
      );
    }

    final usage = decoded['usage'];
    final promptTokens = usage is Map ? usage['prompt_tokens'] : null;
    final completionTokens = usage is Map ? usage['completion_tokens'] : null;

    return AiCompletion(
      content: (message['content'] as String).trim(),
      model: decoded['model'] is String
          ? decoded['model'] as String
          : connection.modelId,
      promptTokens: promptTokens is int ? promptTokens : null,
      completionTokens: completionTokens is int ? completionTokens : null,
    );
  }

  String _messageForStatus(int statusCode) {
    return switch (statusCode) {
      401 || 403 => 'Provider authentication failed. Check the API key.',
      404 => 'Provider endpoint or model was not found.',
      408 || 504 => 'The provider request timed out.',
      429 => 'Provider rate limit or quota reached.',
      >= 500 => 'The provider service is temporarily unavailable.',
      _ => 'The provider rejected the request (HTTP $statusCode).',
    };
  }

  void close() {
    if (_ownsClient) _httpClient.close();
  }
}
