import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import '../comunidad/formato.dart';
import '../comunidad/widgets/piezas.dart';
import 'camara_screen.dart';
import 'nota_model.dart';
import 'notas_service.dart';

/// Notas con foto guardadas en el teléfono: consultar, buscar, editar y borrar.
class NotasScreen extends StatefulWidget {
  const NotasScreen({super.key});

  @override
  State<NotasScreen> createState() => _NotasScreenState();
}

class _NotasScreenState extends State<NotasScreen> {
  final _buscar = TextEditingController();
  List<Nota> _notas = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _buscar.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    try {
      final notas = await NotasService.listar();
      if (!mounted) return;
      setState(() {
        _notas = notas;
        _cargando = false;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _cargando = false;
      });
    }
  }

  List<Nota> get _filtradas {
    final q = _buscar.text.trim().toLowerCase();
    if (q.isEmpty) return _notas;
    return _notas
        .where(
          (n) =>
              n.titulo.toLowerCase().contains(q) ||
              n.texto.toLowerCase().contains(q),
        )
        .toList();
  }

  Future<void> _abrir([Nota? nota]) async {
    final guardo = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (_) => CamaraScreen(nota: nota)));
    if (guardo == true) await _cargar();
  }

  Future<void> _eliminar(Nota nota) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar nota'),
        content: Text('Se borrará "${nota.titulo}" y su foto.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmar != true) return;
    try {
      await NotasService.eliminar(nota);
      await _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrir(),
        icon: const Icon(Icons.add_a_photo),
        label: const Text('Nueva nota'),
      ),
      body: _cuerpo(context),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_error != null) {
      return ErrorReintentar(mensaje: _error!, onReintentar: _cargar);
    }
    if (_notas.isEmpty) {
      return const EstadoVacio(
        icono: Icons.note_add_outlined,
        mensaje: 'Aún no tienes notas.\nToma una foto y guárdala con una nota.',
      );
    }
    final lista = _filtradas;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _buscar,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  hintText: 'Buscar notas',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            Expanded(
              child: lista.isEmpty
                  ? const EstadoVacio(
                      icono: Icons.search_off,
                      mensaje: 'No hay notas con esa búsqueda.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                      itemCount: lista.length,
                      itemBuilder: (context, i) => _tarjeta(lista[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tarjeta(Nota nota) {
    final tema = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => _abrir(nota),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 72,
                  height: 72,
                  child: nota.rutaFoto == null
                      ? ColoredBox(
                          color: tema.colorScheme.surfaceContainerHighest,
                          child: Icon(
                            Icons.notes,
                            color: tema.colorScheme.outline,
                          ),
                        )
                      : Image.file(
                          File(nota.rutaFoto!),
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, pila) => ColoredBox(
                            color: tema.colorScheme.surfaceContainerHighest,
                            child: Icon(
                              Icons.broken_image,
                              color: tema.colorScheme.outline,
                            ),
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nota.titulo,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (nota.texto.isNotEmpty)
                      Text(
                        nota.texto,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    const SizedBox(height: 4),
                    Text(
                      fechaHora(nota.fecha),
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Eliminar nota',
                icon: Icon(Icons.delete_outline, color: tema.colorScheme.error),
                onPressed: () => _eliminar(nota),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
