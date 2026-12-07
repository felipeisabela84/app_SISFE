import 'package:material_ui/material_ui.dart';

class AppTheme {
  static final ThemeData claro = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: Colors.indigo,
    appBarTheme: const AppBarTheme(centerTitle: true),
  );

  /// Mismo estilo en modo oscuro (sigue el ajuste del sistema).
  static final ThemeData oscuro = ThemeData(
    useMaterial3: true,
    colorSchemeSeed: Colors.indigo,
    brightness: Brightness.dark,
    appBarTheme: const AppBarTheme(centerTitle: true),
  );
}