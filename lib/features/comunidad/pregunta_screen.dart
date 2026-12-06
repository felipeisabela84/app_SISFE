import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import 'comunidad_service.dart';
import 'formato.dart';
import 'publicacion_model.dart';
import 'widgets/piezas.dart';

/// Una pregunta del foro con sus respuestas, y un campo para responder.
class PreguntaScreen extends StatefulWidget {
  final String preguntaId;
  final String titulo;

  const PreguntaScreen({
    super.key,
    required this.preguntaId,
    required this.titulo,
  });

  @override
  State<PreguntaScreen> createState() => _PreguntaScreenState();
}

class _PreguntaScreenState extends State<PreguntaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _respuestaCtrl = TextEditingController();
  Pregunta? _pregunta;
  bool _cargando = true;
  bool _enviando = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _respuestaCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _pregunta == null;
      _error = null;
    });
    try {
      final p = await ComunidadService.pregunta(widget.preguntaId);
      if (!mounted) return;
      setState(() {
        _pregunta = p;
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

  Future<void> _responder() async {
    if (_enviando || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _enviando = true);
    try {
      await ComunidadService.responder(widget.preguntaId, _respuestaCtrl.text);
      if (!mounted) return;
      _respuestaCtrl.clear();
      FocusScope.of(context).unfocus();
      await _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pregunta')),
      body: Column(
        children: [
          Expanded(child: _cuerpo(context)),
          if (_pregunta != null) _barraRespuesta(context),
        ],
      ),
    );
  }

  Widget _cuerpo(BuildContext context) {
    if (_cargando) return const Cargando();
    final p = _pregunta;
    if (p == null) {
      return ErrorReintentar(
        mensaje: _error ?? 'No se pudo cargar la pregunta.',
        onReintentar: _cargar,
      );
    }
    final tema = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _cargar,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _autor(p.autor, p.autorFotoUrl, p.creado),
                      const SizedBox(height: 12),
                      Text(
                        p.titulo,
                        style: tema.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(p.contenido),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                p.respuestas.length == 1
                    ? '1 respuesta'
                    : '${p.respuestas.length} respuestas',
                style: tema.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              if (p.respuestas.isEmpty)
                Text(
                  'Aún nadie ha respondido. ¡Sé el primero!',
                  style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
                ),
              for (final r in p.respuestas)
                Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _autor(r.autor, r.autorFotoUrl, r.creado),
                        const SizedBox(height: 8),
                        Text(r.contenido),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _autor(String nombre, String? foto, String fecha) {
    final tema = Theme.of(context);
    return Row(
      children: [
        AvatarAutor(nombre: nombre, fotoUrl: foto, radio: 16),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                nombre.isEmpty ? 'Anónimo' : nombre,
                style: const TextStyle(fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                fechaHora(fecha),
                style: tema.textTheme.bodySmall?.copyWith(
                  color: tema.colorScheme.outline,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _barraRespuesta(BuildContext context) {
    return Material(
      elevation: 8,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Form(
            key: _formKey,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _respuestaCtrl,
                    minLines: 1,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Escribe una respuesta',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Escribe tu respuesta'
                        : null,
                  ),
                ),
                const SizedBox(width: 4),
                _enviando
                    ? const Padding(
                        padding: EdgeInsets.all(12),
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : IconButton.filled(
                        tooltip: 'Enviar respuesta',
                        onPressed: _responder,
                        icon: const Icon(Icons.send),
                      ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
