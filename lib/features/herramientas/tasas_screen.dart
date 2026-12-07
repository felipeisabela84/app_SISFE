import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../comunidad/formato.dart';
import '../comunidad/widgets/piezas.dart';

class Tasa {
  final String moneda;
  final String nombre;
  final double dopPorUnidad;

  const Tasa({
    required this.moneda,
    required this.nombre,
    required this.dopPorUnidad,
  });

  factory Tasa.fromJson(Map<String, dynamic> json) => Tasa(
    moneda: json['moneda']?.toString() ?? '',
    nombre: json['nombre']?.toString() ?? '',
    dopPorUnidad: double.tryParse('${json['dop_por_unidad']}') ?? 0,
  );
}

/// Tasas de cambio contra el peso dominicano y conversor (`GET /tasas`).
class TasasScreen extends StatefulWidget {
  const TasasScreen({super.key});

  @override
  State<TasasScreen> createState() => _TasasScreenState();
}

class _TasasScreenState extends State<TasasScreen> {
  final _monto = TextEditingController(text: '100');
  Timer? _debounce;
  List<Tasa> _tasas = [];
  String _fuente = '';
  String _actualizado = '';
  String _moneda = 'USD';
  double? _resultado;
  bool _cargando = true;
  bool _convirtiendo = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _monto.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _tasas.isEmpty;
      _error = null;
    });
    try {
      final data = await ApiClient.get('/tasas');
      final lista = data['tasas'];
      if (!mounted) return;
      final tasas = lista is List
          ? lista
                .whereType<Map>()
                .map((t) => Tasa.fromJson(Map<String, dynamic>.from(t)))
                .toList()
          : <Tasa>[];
      setState(() {
        _tasas = tasas;
        _fuente = data['fuente']?.toString() ?? '';
        _actualizado = data['actualizado']?.toString() ?? '';
        if (tasas.isNotEmpty && !tasas.any((t) => t.moneda == _moneda)) {
          _moneda = tasas.first.moneda;
        }
        _cargando = false;
      });
      await _convertir();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  void _alCambiar() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _convertir);
  }

  Future<void> _convertir() async {
    final monto = double.tryParse(_monto.text.replaceAll(',', '.'));
    if (monto == null || monto < 0) {
      setState(() => _resultado = null);
      return;
    }
    setState(() => _convirtiendo = true);
    final montoTexto = monto == monto.roundToDouble()
        ? monto.toStringAsFixed(0)
        : '$monto';
    try {
      final data = await ApiClient.get(
        '/tasas?${Uri(queryParameters: {'monto': montoTexto, 'de': _moneda, 'a': 'DOP'}).query}',
      );
      final conv = data['conversion'];
      if (!mounted) return;
      setState(
        () => _resultado = conv is Map
            ? double.tryParse('${conv['resultado']}')
            : null,
      );
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _convirtiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_error != null && _tasas.isEmpty) {
      return ErrorReintentar(mensaje: _error!, onReintentar: _cargar);
    }
    final tema = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _cargar,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              _conversor(context),
              const SizedBox(height: 16),
              Text(
                'Tasas actuales',
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final t in _tasas)
                      ListTile(
                        dense: true,
                        leading: SizedBox(
                          width: 44,
                          child: Text(
                            t.moneda,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(t.nombre),
                        trailing: Text(dinero(t.dopPorUnidad)),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                [
                  if (_fuente.isNotEmpty) _fuente,
                  if (_actualizado.isNotEmpty)
                    'Actualizado: ${fechaHora(_actualizado)}',
                ].join('\n'),
                style: tema.textTheme.bodySmall?.copyWith(
                  color: tema.colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _conversor(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Convertir a pesos dominicanos',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 3,
                  child: TextField(
                    controller: _monto,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => _alCambiar(),
                    decoration: const InputDecoration(
                      labelText: 'Monto',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _tasas.any((t) => t.moneda == _moneda)
                        ? _moneda
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Moneda',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final t in _tasas)
                        DropdownMenuItem(
                          value: t.moneda,
                          child: Text(t.moneda),
                        ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _moneda = v);
                      _convertir();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  _resultado == null ? '—' : dinero(_resultado!),
                  style: tema.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: _convirtiendo ? tema.colorScheme.outline : null,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
