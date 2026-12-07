import 'dart:async';
import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../models/cliente.dart';
import '../../models/producto.dart';

Future<Cliente?> elegirCliente(BuildContext context) {
  return showModalBottomSheet<Cliente>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _HojaBusqueda<Cliente>(
      encabezado: 'Elegir cliente',
      ruta: '/clientes',
      claveLista: 'clientes',
      desdeJson: Cliente.fromJson,
      linea1: (c) => c.nombre,
      linea2: (c) => c.rnc.isEmpty ? 'Sin RNC' : 'RNC ${c.rnc}',
    ),
  );
}

Future<Producto?> elegirProducto(BuildContext context) {
  return showModalBottomSheet<Producto>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _HojaBusqueda<Producto>(
      encabezado: 'Elegir producto',
      ruta: '/productos',
      extra: '&activo=true',
      claveLista: 'productos',
      desdeJson: Producto.fromJson,
      linea1: (p) => p.nombre,
      linea2: (p) =>
          '${dinero(p.precio)} · ITBIS ${p.tasaItbis.toStringAsFixed(0)}%',
    ),
  );
}

class _HojaBusqueda<T> extends StatefulWidget {
  final String encabezado;
  final String ruta;
  final String extra;
  final String claveLista;
  final T Function(Map<String, dynamic>) desdeJson;
  final String Function(T) linea1;
  final String Function(T) linea2;

  const _HojaBusqueda({
    required this.encabezado,
    required this.ruta,
    this.extra = '',
    required this.claveLista,
    required this.desdeJson,
    required this.linea1,
    required this.linea2,
  });

  @override
  State<_HojaBusqueda<T>> createState() => _HojaBusquedaState<T>();
}

class _HojaBusquedaState<T> extends State<_HojaBusqueda<T>> {
  final _ctrl = TextEditingController();
  Timer? _espera;
  List<T> _items = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _buscar();
  }

  @override
  void dispose() {
    _espera?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final q = Uri.encodeQueryComponent(_ctrl.text.trim());
      final data = await ApiClient.get(
        '${widget.ruta}?por_pagina=30&q=$q${widget.extra}',
      );
      final lista = (data[widget.claveLista] as List? ?? [])
          .map((e) => widget.desdeJson(e as Map<String, dynamic>))
          .toList();
      if (!mounted) return;
      setState(() => _items = lista);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is ApiException
          ? e.mensaje
          : 'No se pudo conectar. Revisa tu internet.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Widget _contenido() {
    if (_cargando) return const Cargando();
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Text(_error!),
        ),
      );
    }
    if (_items.isEmpty) return const Center(child: Text('Sin resultados'));
    return ListView.builder(
      itemCount: _items.length,
      itemBuilder: (context, i) {
        final it = _items[i];
        return ListTile(
          title: Text(widget.linea1(it)),
          subtitle: Text(widget.linea2(it)),
          onTap: () => Navigator.of(context).pop(it),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final alto = MediaQuery.of(context).size.height * 0.75;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: alto,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                widget.encabezado,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _ctrl,
                decoration: const InputDecoration(
                  hintText: 'Buscar...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
                onChanged: (_) {
                  _espera?.cancel();
                  _espera = Timer(const Duration(milliseconds: 400), _buscar);
                },
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _contenido()),
          ],
        ),
      ),
    );
  }
}