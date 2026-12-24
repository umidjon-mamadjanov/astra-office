import 'package:material_ui/material_ui.dart';

class AgentsPage extends StatelessWidget {
  const AgentsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.groups_rounded, size: 48),
            const SizedBox(height: 16),
            Text('Agents', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'Create and configure your AI team here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
