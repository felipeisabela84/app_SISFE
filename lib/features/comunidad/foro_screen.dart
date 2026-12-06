import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import 'comunidad_service.dart';
import 'formato.dart';
import 'pregunta_screen.dart';
import 'publicacion_model.dart';
import 'widgets/piezas.dart';

/// Foro de la comunidad: ver, buscar y publicar preguntas.
class ForoScreen extends StatefulWidget {
  const ForoScreen({super.key});

  @override
  State<ForoScreen> createState() => _ForoScreenState();
}

class _ForoScreenState extends State<ForoScreen> {
  final _scroll = ScrollController();
  final _buscarCtrl = TextEditingController();
  final List<Pregunta> _preguntas = [];
  Timer? _debounce;
  bool _soloMiApp = false;
  int _pagina = 0;
  int _total = 0;
  bool _cargando = true;
  bool _cargandoMas = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_alDesplazar);
    _cargar(reiniciar: true);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _scroll.dispose();
    _buscarCtrl.dispose();
    super.dispose();
  }

  void _alDesplazar() {
    if (_scroll.hasClients &&
        _scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      _cargar();
    }
  }

  void _alBuscar(String _) {
    _debounce?.cancel();
    _debounce = Timer(
      const Duration(milliseconds: 450),
      () => _cargar(reiniciar: true),
    );
  }

  Future<void> _cargar({bool reiniciar = false}) async {
    if (!reiniciar && (_cargandoMas || _preguntas.length >= _total)) return;
    setState(() {
      if (reiniciar) {
        _cargando = _preguntas.isEmpty;
        _error = null;
      } else {
        _cargandoMas = true;
      }
    });

    final pagina = reiniciar ? 1 : _pagina + 1;
    try {
      final r = await ComunidadService.preguntas(
        buscar: _buscarCtrl.text,
        soloMiApp: _soloMiApp,
        pagina: pagina,
      );
      if (!mounted) return;
      setState(() {
        if (reiniciar) _preguntas.clear();
        _preguntas.addAll(r.preguntas);
        _total = r.total;
        _pagina = pagina;
      });
    } catch (e) {
      if (!mounted) return;
      if (_preguntas.isEmpty) {
        setState(() => _error = e.toString());
      } else {
        mostrarError(context, e);
      }
    } finally {
      if (mounted) {
        setState(() {
          _cargando = false;
          _cargandoMas = false;
        });
      }
    }
  }

  Future<void> _abrir(Pregunta p) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PreguntaScreen(preguntaId: p.id, titulo: p.titulo),
      ),
    );
    // Al volver puede haber nuevas respuestas.
    if (mounted) _cargar(reiniciar: true);
  }

  Future<void> _preguntar() async {
    final nueva = await showModalBottomSheet<Pregunta>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _NuevaPreguntaSheet(),
    );
    if (nueva != null && mounted) await _abrir(nueva);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _preguntar,
        icon: const Icon(Icons.edit),
        label: const Text('Preguntar'),
      ),
      body: Column(
        children: [
          _filtros(context),
          Expanded(child: _lista(context)),
        ],
      ),
    );
  }

  Widget _filtros(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Column(
            children: [
              TextField(
                controller: _buscarCtrl,
                onChanged: _alBuscar,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: 'Buscar preguntas',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _buscarCtrl.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpiar búsqueda',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _buscarCtrl.clear();
                            _cargar(reiniciar: true);
                            setState(() {});
                          },
                        ),
                  border: const OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Todas')),
                    ButtonSegment(value: true, label: Text('De mi app')),
                  ],
                  selected: {_soloMiApp},
                  onSelectionChanged: (s) {
                    setState(() => _soloMiApp = s.first);
                    _cargar(reiniciar: true);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _lista(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_error != null) {
      return ErrorReintentar(
        mensaje: _error!,
        onReintentar: () => _cargar(reiniciar: true),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _cargar(reiniciar: true),
      child: _preguntas.isEmpty
          ? EstadoVacio(
              icono: Icons.forum,
              mensaje: _buscarCtrl.text.trim().isEmpty
                  ? 'Aún no hay preguntas. ¡Haz la primera!'
                  : 'No encontramos preguntas con esa búsqueda.',
            )
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView.builder(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  // Espacio extra para que el botón flotante no tape la última.
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                  itemCount: _preguntas.length + (_cargandoMas ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i >= _preguntas.length) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Cargando(),
                      );
                    }
                    final p = _preguntas[i];
                    return _TarjetaPregunta(
                      pregunta: p,
                      onTap: () => _abrir(p),
                    );
                  },
                ),
              ),
            ),
    );
  }
}

class _TarjetaPregunta extends StatelessWidget {
  final Pregunta pregunta;
  final VoidCallback onTap;

  const _TarjetaPregunta({required this.pregunta, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final n = pregunta.totalRespuestas;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AvatarAutor(
                nombre: pregunta.autor,
                fotoUrl: pregunta.autorFotoUrl,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      pregunta.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${pregunta.autor.isEmpty ? 'Anónimo' : pregunta.autor}'
                      ' · ${fechaCorta(pregunta.creado)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Tooltip(
                message: n == 1 ? '1 respuesta' : '$n respuestas',
                child: Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.chat_bubble_outline, size: 16),
                  label: Text('$n'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Formulario para publicar una pregunta nueva (`POST /foro/preguntas`).
class _NuevaPreguntaSheet extends StatefulWidget {
  const _NuevaPreguntaSheet();

  @override
  State<_NuevaPreguntaSheet> createState() => _NuevaPreguntaSheetState();
}

class _NuevaPreguntaSheetState extends State<_NuevaPreguntaSheet> {
  final _formKey = GlobalKey<FormState>();
  final _tituloCtrl = TextEditingController();
  final _contenidoCtrl = TextEditingController();
  bool _enviando = false;
  String? _error;

  @override
  void dispose() {
    _tituloCtrl.dispose();
    _contenidoCtrl.dispose();
    super.dispose();
  }

  Future<void> _publicar() async {
    if (_enviando || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _enviando = true;
      _error = null;
    });
    try {
      final p = await ComunidadService.crearPregunta(
        _tituloCtrl.text,
        _contenidoCtrl.text,
      );
      if (mounted) Navigator.of(context).pop(p);
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _enviando = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Sube el formulario por encima del teclado.
      padding: EdgeInsets.fromLTRB(
        16,
        0,
        16,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nueva pregunta',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _tituloCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Título',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => (v == null || v.trim().length < 5)
                    ? 'El título debe tener al menos 5 caracteres'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _contenidoCtrl,
                minLines: 3,
                maxLines: 6,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Describe tu duda',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Describe tu duda' : null,
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _enviando ? null : _publicar,
                child: _enviando
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Publicar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
