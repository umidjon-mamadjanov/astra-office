import 'package:material_ui/material_ui.dart';

import '../core/database/astra_database.dart';
import '../core/design_system/app_theme.dart';
import 'app_shell.dart';

class AstraOfficeApp extends StatefulWidget {
  const AstraOfficeApp({super.key, this.database});

  final AstraDatabase? database;

  @override
  State<AstraOfficeApp> createState() => _AstraOfficeAppState();
}

class _AstraOfficeAppState extends State<AstraOfficeApp> {
  late final AstraDatabase _database;
  late final bool _ownsDatabase;

  @override
  void initState() {
    super.initState();
    _ownsDatabase = widget.database == null;
    _database = widget.database ?? AstraDatabase();
  }

  @override
  void dispose() {
    if (_ownsDatabase) {
      _database.close();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Astra Office',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.dark,
      home: AppShell(database: _database),
    );
  }
}
