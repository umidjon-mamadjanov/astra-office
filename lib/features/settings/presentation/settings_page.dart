import 'package:material_ui/material_ui.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.settings_rounded, size: 48),
            const SizedBox(height: 16),
            Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'Provider connections and application preferences will live here.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
