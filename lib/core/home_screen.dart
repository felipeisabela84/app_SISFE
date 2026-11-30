import 'package:material_ui/material_ui.dart';
import 'storage_service.dart';
import '../features/auth/login_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/emitir/emitir_screen.dart';
import '../features/facturas/facturas_screen.dart';
import '../features/clientes_productos/clientes_screen.dart';
import '../features/clientes_productos/productos_screen.dart';
import '../features/contenido/noticias_screen.dart';
import '../features/contenido/videos_screen.dart';
import '../features/contenido/foro_screen.dart';
import '../features/camara/perfil_screen.dart';

class _Modulo {
  final String titulo;
  final IconData icono;
  final Widget pantalla;
  const _Modulo(this.titulo, this.icono, this.pantalla);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _indice = 0;

  final List<_Modulo> _modulos = const [
    _Modulo('Inicio', Icons.dashboard, DashboardScreen()),
    _Modulo('Nueva factura', Icons.receipt_long, EmitirScreen()),
    _Modulo('Mis facturas', Icons.list_alt, FacturasScreen()),
    _Modulo('Clientes', Icons.people, ClientesScreen()),
    _Modulo('Productos', Icons.inventory_2, ProductosScreen()),
    _Modulo('Noticias', Icons.newspaper, NoticiasScreen()),
    _Modulo('Videos', Icons.video_library, VideosScreen()),
    _Modulo('Foro', Icons.forum, ForoScreen()),
    _Modulo('Perfil', Icons.person, PerfilScreen()),
  ];

  Future<void> _cerrarSesion() async {
    // Módulo I: aquí se llamará también a POST /auth/logout
    await StorageService.borrarToken();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final actual = _modulos[_indice];
    return Scaffold(
      appBar: AppBar(title: Text(actual.titulo)),
      drawer: Drawer(
        child: ListView(
          children: [
            const DrawerHeader(
              child: Text('Facturación electrónica',
                  style: TextStyle(fontSize: 20)),
            ),
            for (var i = 0; i < _modulos.length; i++)
              ListTile(
                leading: Icon(_modulos[i].icono),
                title: Text(_modulos[i].titulo),
                selected: i == _indice,
                onTap: () {
                  setState(() => _indice = i);
                  Navigator.pop(context);
                },
              ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Cerrar sesión'),
              onTap: _cerrarSesion,
            ),
          ],
        ),
      ),
      body: actual.pantalla,
    );
  }
}