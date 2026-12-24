import 'package:material_ui/material_ui.dart';

abstract final class AppTheme {
  static const Color _seedColor = Color(0xFF183A5A);

  static ThemeData get dark => ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: _seedColor,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFF101820),
      );
}
