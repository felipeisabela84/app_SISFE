import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import 'comunidad_service.dart';
import 'formato.dart';
import 'publicacion_model.dart';
import 'widgets/piezas.dart';

/// Detalle de una noticia (`GET /noticias/{id}`).
/// [resumen] se muestra de inmediato mientras llega el texto completo.
class NoticiaDetalleScreen extends StatefulWidget {
  final Noticia resumen;

  const NoticiaDetalleScreen({super.key, required this.resumen});

  @override
  State<NoticiaDetalleScreen> createState() => _NoticiaDetalleScreenState();
}

class _NoticiaDetalleScreenState extends State<NoticiaDetalleScreen> {
  Noticia? _completa;
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final n = await ComunidadService.noticia(widget.resumen.id);
      if (!mounted) return;
      setState(() {
        _completa = n;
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final n = _completa ?? widget.resumen;
    return Scaffold(
      appBar: AppBar(title: const Text('Noticia')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (n.imagen != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ImagenRed(url: n.imagen!),
                ),
              const SizedBox(height: 16),
              Text(
                n.titulo,
                style: tema.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                fechaCorta(n.fecha),
                style: tema.textTheme.bodySmall?.copyWith(
                  color: tema.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              if (_cargando && _completa == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Cargando(),
                )
              else if (_error != null && _completa == null) ...[
                Text(n.descripcion),
                const SizedBox(height: 16),
                Text(_error!, style: TextStyle(color: tema.colorScheme.error)),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _cargar,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                ),
              ] else
                Text(
                  n.contenido.isNotEmpty ? n.contenido : n.descripcion,
                  style: tema.textTheme.bodyLarge?.copyWith(height: 1.5),
                ),
              const SizedBox(height: 24),
              if (n.url.isNotEmpty)
                OutlinedButton.icon(
                  onPressed: () => abrirEnlace(context, n.url),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Ver en remolacha.net'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
