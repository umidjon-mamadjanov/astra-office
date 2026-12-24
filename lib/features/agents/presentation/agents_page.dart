import 'package:material_ui/material_ui.dart';

import '../../company/data/local_company_repository.dart';
import '../../company/domain/company.dart';
import '../data/local_agent_repository.dart';
import '../domain/agent.dart';

class AgentsPage extends StatefulWidget {
  const AgentsPage({
    super.key,
    required this.companies,
    required this.agents,
  });

  final LocalCompanyRepository companies;
  final LocalAgentRepository agents;

  @override
  State<AgentsPage> createState() => _AgentsPageState();
}

class _AgentsPageState extends State<AgentsPage> {
  String? _selectedCompanyId;

  Future<void> _createAgent(BuildContext context, String companyId) async {
    final nameController = TextEditingController();
    final roleController = TextEditingController();
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Create AI agent'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Agent name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: roleController,
              decoration: const InputDecoration(
                labelText: 'Role',
                hintText: 'e.g. Researcher',
              ),
              onSubmitted: (_) => Navigator.of(dialogContext).pop((
                nameController.text,
                roleController.text,
              )),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop((
              nameController.text,
              roleController.text,
            )),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    nameController.dispose();
    roleController.dispose();

    if (result == null ||
        result.$1.trim().isEmpty ||
        result.$2.trim().isEmpty) {
      return;
    }

    try {
      await widget.agents.create(
        companyId: companyId,
        name: result.$1,
        role: result.$2,
      );
    } on ArgumentError {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter both an agent name and role.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Company>>(
      stream: widget.companies.watchAll(),
      builder: (context, companySnapshot) {
        if (companySnapshot.hasError) {
          return const Center(child: Text('Could not load company workspaces.'));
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
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.smart_toy_outlined),
                        ),
                        title: Text(agent.name),
                        subtitle: Text(agent.role),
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
