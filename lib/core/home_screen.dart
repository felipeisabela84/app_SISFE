import 'package:material_ui/material_ui.dart';
import 'api_client.dart';
import 'storage_service.dart';
import 'widgets/ui_helpers.dart';
import '../models/usuario.dart';
import '../features/auth/change_password_screen.dart';
import '../features/auth/login_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/emitir/emitir_screen.dart';
import '../features/facturas/facturas_screen.dart';
import '../features/clientes_productos/clientes_screen.dart';
import '../features/clientes_productos/productos_screen.dart';
import '../features/comunidad/noticias_screen.dart';
import '../features/comunidad/videos_screen.dart';
import '../features/comunidad/foro_screen.dart';
import '../features/camara/perfil_screen.dart';
import '../features/camara/verificar_screen.dart';
import '../features/camara/notas_screen.dart';
import '../features/facturas/mapa_facturas_screen.dart';
import '../features/herramientas/tasas_screen.dart';
import '../features/empresa/empresa_screen.dart';

class _Modulo {
  final String titulo;
  final IconData icono;
  final Widget pantalla;
  final String? seccion; // título de la sección; solo el primero de cada grupo
  const _Modulo(this.titulo, this.icono, this.pantalla, [this.seccion]);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _indice = 0;
  late Future<Usuario> _usuarioFuturo;

  final List<_Modulo> _modulos = const [
    _Modulo('Inicio', Icons.dashboard, DashboardScreen()),
    _Modulo('Nueva factura', Icons.receipt_long, EmitirScreen(), 'Facturación'),
    _Modulo('Mis facturas', Icons.list_alt, FacturasScreen()),
    _Modulo('Mapa de facturas', Icons.map, MapaFacturasScreen()),
    _Modulo('Clientes', Icons.people, ClientesScreen(), 'Gestión'),
    _Modulo('Productos', Icons.inventory_2, ProductosScreen()),
    _Modulo('Noticias', Icons.newspaper, NoticiasScreen(), 'Comunidad'),
    _Modulo('Videos', Icons.video_library, VideosScreen()),
    _Modulo('Foro', Icons.forum, ForoScreen()),
    _Modulo('Verificar QR', Icons.qr_code_scanner, VerificarScreen(),
        'Herramientas'),
    _Modulo('Mis notas', Icons.note_alt, NotasScreen()),
    _Modulo('Tasas de cambio', Icons.currency_exchange, TasasScreen()),
    _Modulo('Mi empresa', Icons.business, EmpresaScreen(), 'Cuenta'),
    _Modulo('Perfil', Icons.person, PerfilScreen()),
  ];

  @override
  void initState() {
    super.initState();
    _usuarioFuturo = _cargarUsuario();
  }

  Future<Usuario> _cargarUsuario() async {
    final data = await ApiClient.get('/auth/me');
    return Usuario.fromJson(data);
  }

  Future<void> _cerrarSesion() async {
    try {
      await ApiClient.post('/auth/logout');
    } catch (_) {
      // Aunque falle el aviso a la API, igual cerramos la sesión local
    }
    await StorageService.borrarToken();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  Widget _encabezado() {
    return DrawerHeader(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
      ),
      child: FutureBuilder<Usuario>(
        future: _usuarioFuturo,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Cargando();
          }
          final u = snap.data;
          final inicial =
              (u == null || u.nombre.isEmpty) ? '?' : u.nombre[0].toUpperCase();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              CircleAvatar(radius: 24, child: Text(inicial)),
              const SizedBox(height: 8),
              Text(
                u?.nombreCompleto ?? 'Usuario',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(u?.correo ?? ''),
              Text(u == null ? '' : 'Matrícula ${u.matricula}'),
            ],
          );
        },
      ),
    );
  }

  // Título que aparece al inicio de cada sección del menú
  Widget _tituloSeccion(String texto) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 12, 16, 4),
      child: Text(
        texto,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
            ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final actual = _modulos[_indice];
    return Scaffold(
      appBar: AppBar(title: Text(actual.titulo)),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _encabezado(),
            for (var i = 0; i < _modulos.length; i++) ...[
              if (_modulos[i].seccion != null) ...[
                if (i > 0) const Divider(),
                _tituloSeccion(_modulos[i].seccion!),
              ],
              ListTile(
                leading: Icon(_modulos[i].icono),
                title: Text(_modulos[i].titulo),
                selected: i == _indice,
                onTap: () {
                  setState(() => _indice = i);
                  Navigator.pop(context);
                },
              ),
            ],
            const Divider(),
            ListTile(
              leading: const Icon(Icons.password),
              title: const Text('Cambiar clave'),
              onTap: () {
                Navigator.pop(context);
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const ChangePasswordScreen(),
                  ),
                );
              },
            ),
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