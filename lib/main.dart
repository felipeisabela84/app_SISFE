import 'package:material_ui/material_ui.dart';
import 'core/api_client.dart';
import 'core/app_theme.dart';
import 'core/home_screen.dart';
import 'core/storage_service.dart';
import 'features/auth/login_screen.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  ApiClient.onSesionExpirada = () {
    navigatorKey.currentState?.pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  };
  runApp(const MiApp());
}

class MiApp extends StatelessWidget {
  const MiApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Facturación Electrónica',
      navigatorKey: navigatorKey,
      theme: AppTheme.claro,
      darkTheme: AppTheme.oscuro,
      themeMode: ThemeMode.system,
      debugShowCheckedModeBanner: false,
      home: const _Inicio(),
    );
  }
}

class _Inicio extends StatelessWidget {
  const _Inicio();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<String?>(
      future: StorageService.leerToken(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
              body: Center(child: CircularProgressIndicator()));
        }
        return snap.data != null ? const HomeScreen() : const LoginScreen();
      },
    );
  }
}