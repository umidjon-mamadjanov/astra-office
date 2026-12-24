import 'package:material_ui/material_ui.dart';

import '../../company/data/local_company_repository.dart';
import '../../company/domain/company.dart';
import '../../settings/data/provider_connection_repository.dart';
import '../../settings/domain/provider_connection.dart';
import '../data/local_agent_repository.dart';
import '../domain/agent.dart';

class AgentsPage extends StatefulWidget {
  const AgentsPage({
    super.key,
    required this.companies,
    required this.agents,
    required this.providerConnections,
  });

  final LocalCompanyRepository companies;
  final LocalAgentRepository agents;
  final ProviderConnectionRepository providerConnections;

  @override
  State<AgentsPage> createState() => _AgentsPageState();
}

class _AgentsPageState extends State<AgentsPage> {
  String? _selectedCompanyId;

  Future<void> _createAgent(BuildContext context, String companyId) async {
    try {
      final connections = await widget.providerConnections.getAll();
      if (!context.mounted) return;

      final result = await showDialog<_AgentFormResult>(
        context: context,
        builder: (_) => _CreateAgentDialog(connections: connections),
      );

      if (result == null ||
          result.name.trim().isEmpty ||
          result.role.trim().isEmpty) {
        return;
      }

      await widget.agents.create(
        companyId: companyId,
        name: result.name,
        role: result.role,
        connectionId: result.connectionId,
        modelProfileId: result.modelProfileId,
      );
    } on ArgumentError {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Check the agent details and model.')),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not create the AI agent.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Company>>(
      stream: widget.companies.watchAll(),
      builder: (context, companySnapshot) {
        if (companySnapshot.hasError) {
          return const Center(
            child: Text('Could not load company workspaces.'),
          );
        }
        if (!companySnapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final companyList = companySnapshot.data!;
        if (companyList.isEmpty) {
          return const _AgentEmptyState(
            message: 'Create a company in Office before adding agents.',
          );
        }

        final company = companyList.firstWhere(
          (item) => item.id == _selectedCompanyId,
          orElse: () => companyList.first,
        );

        return _CompanyAgentsView(
          company: company,
          companies: companyList,
          agents: widget.agents,
          onCompanyChanged: (value) {
            if (value == null) return;
            setState(() => _selectedCompanyId = value.id);
          },
          onCreate: () => _createAgent(context, company.id),
        );
      },
    );
  }
}

typedef _AgentFormResult = ({
  String name,
  String role,
  String? connectionId,
  String? modelProfileId,
});

class _CreateAgentDialog extends StatefulWidget {
  const _CreateAgentDialog({required this.connections});

  final List<ProviderConnection> connections;

  @override
  State<_CreateAgentDialog> createState() => _CreateAgentDialogState();
}

class _CreateAgentDialogState extends State<_CreateAgentDialog> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _roleController = TextEditingController();
  String _selectedModelProfileId = '';

  @override
  void dispose() {
    _nameController.dispose();
    _roleController.dispose();
    super.dispose();
  }

  void _submit() {
    final selectedConnection = widget.connections.where(
      (item) => item.modelProfileId == _selectedModelProfileId,
    );
    final connection = selectedConnection.isEmpty
        ? null
        : selectedConnection.first;

    Navigator.of(context).pop((
      name: _nameController.text,
      role: _roleController.text,
      connectionId: connection?.id,
      modelProfileId: connection?.modelProfileId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Create AI agent'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _nameController,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Agent name'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _roleController,
            decoration: const InputDecoration(
              labelText: 'Role',
              hintText: 'e.g. Researcher',
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedModelProfileId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Model profile'),
            items: [
              const DropdownMenuItem(
                value: '',
                child: Text('No model assigned'),
              ),
              for (final connection in widget.connections)
                DropdownMenuItem(
                  value: connection.modelProfileId,
                  child: Text(
                    '${connection.displayName} — ${connection.modelDisplayName}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (value) {
              if (value != null) {
                setState(() => _selectedModelProfileId = value);
              }
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Create')),
      ],
    );
  }
}

class _CompanyAgentsView extends StatelessWidget {
  const _CompanyAgentsView({
    required this.company,
    required this.companies,
    required this.agents,
    required this.onCompanyChanged,
    required this.onCreate,
  });

  final Company company;
  final List<Company> companies;
  final LocalAgentRepository agents;
  final ValueChanged<Company?> onCompanyChanged;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'AI team',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              FilledButton.icon(
                onPressed: onCreate,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('New agent'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          DropdownButton<Company>(
            value: company,
            isExpanded: true,
            onChanged: onCompanyChanged,
            items: [
              for (final item in companies)
                DropdownMenuItem(value: item, child: Text(item.name)),
            ],
          ),
          const SizedBox(height: 16),
          Expanded(
            child: StreamBuilder<List<Agent>>(
              stream: agents.watchForCompany(company.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _AgentEmptyState(
                    message: 'Could not load agents.',
                  );
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final items = snapshot.data!;
                if (items.isEmpty) {
                  return const _AgentEmptyState(
                    message: 'Your team is empty. Add the first AI agent.',
                  );
                }

                return ListView.separated(
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, index) {
                    final agent = items[index];
                    final modelLabel =
                        agent.modelProfileName ??
                        (agent.modelProfileId == null
                            ? 'No model assigned'
                            : 'Model unavailable');
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.smart_toy_outlined),
                        ),
                        title: Text(agent.name),
                        subtitle: Text('${agent.role} · $modelLabel'),
                        trailing: Chip(label: Text(agent.status)),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _AgentEmptyState extends StatelessWidget {
  const _AgentEmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}
