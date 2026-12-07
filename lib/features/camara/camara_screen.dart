import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import 'foto_service.dart';
import 'nota_model.dart';
import 'notas_service.dart';

/// Crear o editar una nota: se toma una foto con la cámara (o se elige de la
/// galería) y se asocia a un título y un texto. Devuelve `true` si guardó.
class CamaraScreen extends StatefulWidget {
  final Nota? nota;

  const CamaraScreen({super.key, this.nota});

  @override
  State<CamaraScreen> createState() => _CamaraScreenState();
}

class _CamaraScreenState extends State<CamaraScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titulo;
  late final TextEditingController _texto;

  /// Foto ya guardada de la nota que se edita.
  String? _fotoGuardada;

  /// Foto recién tomada, todavía sin copiar al almacenamiento de la app.
  String? _fotoNueva;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _titulo = TextEditingController(text: widget.nota?.titulo ?? '');
    _texto = TextEditingController(text: widget.nota?.texto ?? '');
    _fotoGuardada = widget.nota?.rutaFoto;
  }

  @override
  void dispose() {
    _titulo.dispose();
    _texto.dispose();
    super.dispose();
  }

  String? get _fotoVisible => _fotoNueva ?? _fotoGuardada;

  Future<void> _tomarFoto() async {
    try {
      final ruta = await FotoService.elegir(context);
      if (ruta != null && mounted) setState(() => _fotoNueva = ruta);
    } catch (e) {
      if (mounted) mostrarError(context, e);
    }
  }

  Future<void> _guardar() async {
    if (_guardando || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _guardando = true);
    try {
      var ruta = _fotoGuardada;
      if (_fotoNueva != null) {
        ruta = await NotasService.guardarFoto(_fotoNueva!);
        await NotasService.borrarFoto(_fotoGuardada);
      }
      final ahora = DateTime.now();
      await NotasService.guardar(
        Nota(
          id: widget.nota?.id ?? '${ahora.microsecondsSinceEpoch}',
          titulo: _titulo.text.trim(),
          texto: _texto.text.trim(),
          rutaFoto: ruta,
          fecha: widget.nota?.fecha ?? ahora.toIso8601String(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        mostrarError(context, e);
        setState(() => _guardando = false);
      }
    }
  }

  void _quitarFoto() {
    // Una foto vieja se borra al guardar; la recién tomada se descarta.
    setState(() {
      if (_fotoNueva != null) {
        _fotoNueva = null;
      } else {
        NotasService.borrarFoto(_fotoGuardada);
        _fotoGuardada = null;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.nota != null;
    return Scaffold(
      appBar: AppBar(title: Text(editando ? 'Editar nota' : 'Nueva nota')),
      body: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _vistaFoto(context),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titulo,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Título',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Escribe un título'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _texto,
                  minLines: 4,
                  maxLines: 8,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nota',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _guardando ? null : _guardar,
                  icon: _guardando
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save),
                  label: const Text('Guardar nota'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _vistaFoto(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final ruta = _fotoVisible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: ruta == null
                ? ColoredBox(
                    color: esquema.surfaceContainerHighest,
                    child: Center(
                      child: Icon(
                        Icons.photo_camera_outlined,
                        size: 56,
                        color: esquema.outline,
                      ),
                    ),
                  )
                : Image.file(
                    File(ruta),
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, pila) => ColoredBox(
                      color: esquema.surfaceContainerHighest,
                      child: Icon(Icons.broken_image, color: esquema.outline),
                    ),
                  ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _tomarFoto,
                icon: const Icon(Icons.photo_camera),
                label: Text(ruta == null ? 'Agregar foto' : 'Cambiar foto'),
              ),
            ),
            if (ruta != null) ...[
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Quitar foto',
                onPressed: _quitarFoto,
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
