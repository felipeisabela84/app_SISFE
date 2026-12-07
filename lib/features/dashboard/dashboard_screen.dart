import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../camara/verificar_screen.dart';
import '../clientes_productos/clientes_screen.dart';
import '../empresa/empresa_screen.dart';
import '../emitir/emitir_screen.dart';
import '../facturas/facturas_screen.dart';
import 'estadisticas_model.dart';
import 'widgets/grafico_facturacion.dart';
import 'widgets/tarjeta_estadistica.dart';

/// Destinos a los que el Dashboard puede enviar al usuario.
/// `HomeScreen` los traduce a un módulo del menú lateral.
class DestinoRapido {
  static const emitir = 'emitir';
  static const facturas = 'facturas';
  static const clientes = 'clientes';
  static const verificar = 'verificar';
  static const empresa = 'empresa';
}

class DashboardScreen extends StatefulWidget {
  /// Si el contenedor lo da, se usa para cambiar de módulo en el menú.
  /// Si no, el Dashboard abre las pantallas por su cuenta.
  final void Function(String destino)? onIrA;

  const DashboardScreen({super.key, this.onIrA});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Estadisticas? _datos;
  String? _nombre;
  bool _empresaConfigurada = true;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _datos == null;
      _error = null;
    });
    try {
      final resultados = await Future.wait([
        ApiClient.get('/estadisticas'),
        // El saludo es secundario: si falla, el Dashboard sigue funcionando.
        ApiClient.get('/auth/me')
            .then<Map<String, dynamic>?>((m) => m)
            .catchError((_) => null),
      ]);
      final stats = Estadisticas.fromJson(resultados[0]!);
      final me = resultados[1];
      final usuario = me?['usuario'];
      if (!mounted) return;
      setState(() {
        _datos = stats;
        if (usuario is Map) {
          _nombre = usuario['nombre']?.toString();
          _empresaConfigurada = usuario['empresa_configurada'] != false;
        }
        _cargando = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  void _ir(String destino, String titulo, Widget pantalla) {
    final cb = widget.onIrA;
    if (cb != null) {
      cb(destino);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(titulo)),
          body: pantalla,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_datos == null) return _vistaError(context);

    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: _contenido(context, _datos!),
            ),
          ),
        ],
      ),
    );
  }

  Widget _vistaError(BuildContext context) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 48),
        Icon(
          Icons.cloud_off,
          size: 56,
          color: Theme.of(context).colorScheme.error,
        ),
        const SizedBox(height: 12),
        Text(
          _error ?? 'No se pudieron cargar las estadísticas.',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 16),
        Center(
          child: FilledButton.icon(
            onPressed: _cargar,
            icon: const Icon(Icons.refresh),
            label: const Text('Reintentar'),
          ),
        ),
      ],
    );
  }

  Widget _contenido(BuildContext context, Estadisticas d) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          _nombre == null || _nombre!.isEmpty ? 'Hola' : 'Hola, $_nombre',
          style: tema.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          'Resumen de tu actividad de facturación',
          style: tema.textTheme.bodyMedium?.copyWith(
            color: tema.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        if (!_empresaConfigurada) ...[
          _avisoEmpresa(context),
          const SizedBox(height: 12),
        ],
        _tarjetaTotal(context, d),
        const SizedBox(height: 12),
        _tarjetasEstado(d),
        const SizedBox(height: 12),
        GraficoFacturacion(
          porDia: d.porDia,
          porMes: d.porMes,
          porTipo: d.porTipo,
        ),
        const SizedBox(height: 12),
        _topProductos(context, d),
        const SizedBox(height: 16),
        _accesosRapidos(context),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _avisoEmpresa(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      color: esquema.tertiaryContainer,
      child: ListTile(
        leading: Icon(Icons.business, color: esquema.onTertiaryContainer),
        title: Text(
          'Configura tu empresa',
          style: TextStyle(color: esquema.onTertiaryContainer),
        ),
        subtitle: Text(
          'Tus facturas salen con tu nombre y logo.',
          style: TextStyle(color: esquema.onTertiaryContainer),
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () =>
            _ir(DestinoRapido.empresa, 'Mi empresa', const EmpresaScreen()),
      ),
    );
  }

  Widget _tarjetaTotal(BuildContext context, Estadisticas d) {
    final esquema = Theme.of(context).colorScheme;
    final r = d.resumen;
    return Card(
      margin: EdgeInsets.zero,
      color: esquema.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Total facturado',
              style: TextStyle(color: esquema.onPrimaryContainer),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                dinero(r.total),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: esquema.onPrimaryContainer,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'ITBIS ${dinero(r.itbis)} · Promedio ${dinero(r.promedio)}\n'
              'No incluye facturas rechazadas',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: esquema.onPrimaryContainer.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjetasEstado(Estadisticas d) {
    final tiles = [
      TarjetaEstadistica(
        titulo: 'Total facturas',
        valor: '${d.totalFacturas}',
        icono: Icons.receipt_long,
        color: Colors.indigo,
      ),
      TarjetaEstadistica(
        titulo: 'Aceptadas',
        valor: '${d.aceptadas}',
        icono: Icons.check_circle,
        color: Colors.green,
      ),
      TarjetaEstadistica(
        titulo: 'Pendientes',
        valor: '${d.pendientes}',
        icono: Icons.schedule,
        color: Colors.orange,
      ),
      TarjetaEstadistica(
        titulo: 'Rechazadas',
        valor: '${d.rechazadas}',
        icono: Icons.cancel,
        color: Colors.red,
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        const espacio = 12.0;
        final columnas = c.maxWidth >= 600 ? 4 : 2;
        final ancho = (c.maxWidth - espacio * (columnas - 1)) / columnas;
        return Wrap(
          spacing: espacio,
          runSpacing: espacio,
          children: [for (final t in tiles) SizedBox(width: ancho, child: t)],
        );
      },
    );
  }

  Widget _topProductos(BuildContext context, Estadisticas d) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                'Más vendidos',
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (d.topProductos.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
                child: Text(
                  'Aún no hay ventas registradas.',
                  style: tema.textTheme.bodyMedium?.copyWith(
                    color: tema.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              for (final p in d.topProductos)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        p.descripcion,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      // Wrap: si unidades y precio no caben juntos (pantalla
                      // angosta o letra grande), el precio baja de línea.
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 12,
                          children: [
                            Text(
                              '${_cantidad(p.cantidad)} '
                              '${p.cantidad == 1 ? 'unidad' : 'unidades'}',
                              style: tema.textTheme.bodySmall?.copyWith(
                                color: tema.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              dinero(p.total),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }

  String _cantidad(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

  Widget _accesosRapidos(BuildContext context) {
    final tema = Theme.of(context);
    final accesos = <Widget>[
      FilledButton.icon(
        onPressed: () =>
            _ir(DestinoRapido.emitir, 'Nueva factura', const EmitirScreen()),
        icon: const Icon(Icons.receipt_long),
        label: const Text('Nueva factura'),
      ),
      FilledButton.tonalIcon(
        onPressed: () =>
            _ir(DestinoRapido.facturas, 'Mis facturas', const FacturasScreen()),
        icon: const Icon(Icons.list_alt),
        label: const Text('Mis facturas'),
      ),
      OutlinedButton.icon(
        onPressed: () =>
            _ir(DestinoRapido.clientes, 'Clientes', const ClientesScreen()),
        icon: const Icon(Icons.people),
        label: const Text('Clientes'),
      ),
      OutlinedButton.icon(
        onPressed: () => _ir(
          DestinoRapido.verificar,
          'Verificar QR',
          const VerificarScreen(),
        ),
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Verificar QR'),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Accesos rápidos',
          style: tema.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: accesos),
      ],
    );
  }
}
