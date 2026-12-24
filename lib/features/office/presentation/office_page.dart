import 'package:material_ui/material_ui.dart';

class OfficePage extends StatelessWidget {
  const OfficePage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.apartment_rounded, size: 56),
            SizedBox(height: 16),
            Text(
              'Your virtual office starts here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Connect one AI provider to activate your team.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
