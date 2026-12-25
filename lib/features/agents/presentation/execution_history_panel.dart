import 'package:material_ui/material_ui.dart';

import '../data/execution_history_repository.dart';

class ExecutionHistoryPanel extends StatelessWidget {
  const ExecutionHistoryPanel({
    super.key,
    required this.repository,
    required this.companyId,
  });

  final ExecutionHistoryRepository repository;
  final String companyId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ExecutionRunRecord>>(
      stream: repository.watchForCompany(companyId),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(child: Text('Could not load execution history.'));
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final runs = snapshot.data!;
        if (runs.isEmpty) {
          return const Center(
            child: Text(
              'No execution runs yet. Run an assigned task to begin.',
            ),
          );
        }
        return ListView.separated(
          itemCount: runs.length,
          separatorBuilder: (_, _) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final run = runs[index];
            return Card(
              child: ListTile(
                leading: Icon(_statusIcon(run.status)),
                title: Text(run.taskTitle ?? run.goal),
                subtitle: Text(
                  '${run.agentName ?? 'Agent'} • ${run.status.replaceAll('_', ' ')}'
                  ' • ${_formatDate(run.createdAt)}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showDetails(context, run),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showDetails(
    BuildContext context,
    ExecutionRunRecord run,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (context) =>
          _ExecutionRunDetailsDialog(repository: repository, run: run),
    );
  }

  IconData _statusIcon(String status) {
    return switch (status) {
      'completed' => Icons.check_circle_outline,
      'failed' => Icons.error_outline,
      'running' => Icons.sync,
      'cancelled' => Icons.cancel_outlined,
      _ => Icons.history,
    };
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day.$month.${local.year} $hour:$minute';
  }
}

class _ExecutionRunDetailsDialog extends StatelessWidget {
  const _ExecutionRunDetailsDialog({
    required this.repository,
    required this.run,
  });

  final ExecutionHistoryRepository repository;
  final ExecutionRunRecord run;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Execution details'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(run.goal, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('Status: ${run.status.replaceAll('_', ' ')}'),
              Text('Agent: ${run.agentName ?? 'Unavailable'}'),
              Text('Created: ${run.createdAt.toLocal()}'),
              if (run.startedAt != null)
                Text('Started: ${run.startedAt!.toLocal()}'),
              if (run.finishedAt != null)
                Text('Finished: ${run.finishedAt!.toLocal()}'),
              const Divider(height: 24),
              Text(
                'Run messages',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              FutureBuilder<List<ExecutionRunMessage>>(
                future: repository.getMessages(run.id),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return const Text('Could not load run messages.');
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.data!.isEmpty) {
                    return const Text('No messages were recorded.');
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final message in snapshot.data!)
                        _RunMessageCard(message: message),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    );
  }
}

class _RunMessageCard extends StatelessWidget {
  const _RunMessageCard({required this.message});

  final ExecutionRunMessage message;

  @override
  Widget build(BuildContext context) {
    final isError = message.type == 'task_error';
    final content = isError
        ? message.payload['error']?.toString() ?? 'Execution failed.'
        : message.payload['content']?.toString() ?? 'No text result.';
    final model = message.payload['model']?.toString();
    final promptTokens = message.payload['prompt_tokens'];
    final completionTokens = message.payload['completion_tokens'];

    return Card(
      color: isError
          ? Theme.of(context).colorScheme.errorContainer
          : Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(isError ? 'Error' : 'Agent result'),
            const SizedBox(height: 6),
            SelectableText(content),
            if (model != null) ...[
              const SizedBox(height: 8),
              Text('Model: $model'),
            ],
            if (promptTokens != null || completionTokens != null)
              Text(
                'Tokens: ${promptTokens ?? 0} prompt • ${completionTokens ?? 0} completion',
              ),
          ],
        ),
      ),
    );
  }
}
