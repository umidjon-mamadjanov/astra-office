import 'package:material_ui/material_ui.dart';

import '../core/design_system/app_theme.dart';
import 'app_shell.dart';

class AstraOfficeApp extends StatelessWidget {
  const AstraOfficeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Astra Office',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: const AppShell(),
    );
  }
}
