import 'package:material_ui/material_ui.dart';

import '../data/openai_compatible_client.dart';
import '../data/provider_connection_repository.dart';
import '../domain/provider_connection.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.connections,
    required this.aiClient,
  });

  final ProviderConnectionRepository connections;
  final OpenAiCompatibleClient aiClient;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _nameController = TextEditingController(text: 'My AI provider');
  final _baseUrlController = TextEditingController(
    text: 'https://api.openai.com/v1',
  );
  final _modelNameController = TextEditingController(text: 'Default model');
  final _modelIdController = TextEditingController();
  final _apiKeyController = TextEditingController();

  bool _saving = false;
  String? _testingConnectionId;
  String? _message;
  String? _error;
  late Future<List<ProviderConnection>> _connectionsFuture;

  @override
  void initState() {
    super.initState();
    _connectionsFuture = widget.connections.getAll();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _baseUrlController.dispose();
    _modelNameController.dispose();
    _modelIdController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _refreshConnections() async {
    setState(() => _connectionsFuture = widget.connections.getAll());
  }

  Future<void> _saveConnection() async {
    setState(() {
      _saving = true;
      _message = null;
      _error = null;
    });

    try {
      await widget.connections.createOpenAiCompatible(
        displayName: _nameController.text,
        baseUrl: _baseUrlController.text,
        apiKey: _apiKeyController.text,
        modelDisplayName: _modelNameController.text,
        modelId: _modelIdController.text,
      );
      _apiKeyController.clear();
      _modelIdController.clear();
      await _refreshConnections();
      if (mounted) {
        setState(() => _message = 'Provider connection saved securely.');
      }
    } on ArgumentError catch (error) {
      if (mounted) {
        setState(() => _error = error.message.toString());
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not save the provider connection.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _testConnection(ProviderConnection connection) async {
    setState(() {
      _testingConnectionId = connection.id;
      _message = null;
      _error = null;
    });

    try {
      final result = await widget.aiClient.complete(
        connection: connection,
        messages: const [
          AiMessage(
            role: 'user',
            content: 'Reply with exactly: Astra Office connection OK.',
          ),
        ],
        temperature: 0,
        maxTokens: 24,
      );
      if (mounted) {
        setState(() => _message = 'Connection successful: ${result.content}');
      }
    } on ProviderRequestException catch (error) {
      if (mounted) {
        setState(() => _error = error.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Connection test failed.');
      }
    } finally {
      if (mounted) {
        setState(() => _testingConnectionId = null);
      }
    }
  }

  Future<void> _deleteConnection(ProviderConnection connection) async {
    try {
      await widget.connections.delete(connection.id);
      await _refreshConnections();
      if (mounted) {
        setState(() => _message = 'Provider connection removed.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not remove the provider connection.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('AI provider', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'Connect an OpenAI-compatible API. The API key is stored in '
          'platform secure storage; the local database keeps only its reference. '
          'Never paste a real key into chat or logs.',
        ),
        const SizedBox(height: 20),
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(labelText: 'Connection name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _baseUrlController,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'HTTPS API base URL',
            hintText: 'https://api.example.com/v1',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _modelNameController,
          decoration: const InputDecoration(labelText: 'Model display name'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _modelIdController,
          decoration: const InputDecoration(
            labelText: 'Model ID',
            hintText: 'Exact model ID from your provider',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _apiKeyController,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'API key',
            helperText:
                'Stored locally using the operating system secure store.',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _saving ? null : _saveConnection,
          icon: _saving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.lock_outline_rounded),
          label: Text(_saving ? 'Saving…' : 'Save connection'),
        ),
        if (_message != null) ...[
          const SizedBox(height: 12),
          Text(
            _message!,
            style: TextStyle(color: Theme.of(context).colorScheme.primary),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(
            _error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        const SizedBox(height: 28),
        Text(
          'Saved connections',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 8),
        FutureBuilder<List<ProviderConnection>>(
          future: _connectionsFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('Could not load provider connections.');
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final connections = snapshot.data!;
            if (connections.isEmpty) {
              return const Text('No provider connections configured.');
            }
            return Column(
              children: [
                for (final connection in connections)
                  Card(
                    child: ListTile(
                      title: Text(connection.displayName),
                      subtitle: Text(
                        '${connection.modelDisplayName} · ${connection.modelId}\n'
                        '${connection.baseUrl}',
                      ),
                      isThreeLine: true,
                      trailing: Wrap(
                        spacing: 0,
                        children: [
                          IconButton(
                            tooltip: 'Test connection',
                            onPressed: _testingConnectionId == null
                                ? () => _testConnection(connection)
                                : null,
                            icon: _testingConnectionId == connection.id
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.wifi_tethering_rounded),
                          ),
                          IconButton(
                            tooltip: 'Remove connection',
                            onPressed: () => _deleteConnection(connection),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}
