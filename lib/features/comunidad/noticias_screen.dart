import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import 'comunidad_service.dart';
import 'formato.dart';
import 'noticia_detalle_screen.dart';
import 'publicacion_model.dart';
import 'widgets/piezas.dart';

/// Lista de noticias con foto, paginada (carga más al llegar al final).
class NoticiasScreen extends StatefulWidget {
  const NoticiasScreen({super.key});

  @override
  State<NoticiasScreen> createState() => _NoticiasScreenState();
}

class _NoticiasScreenState extends State<NoticiasScreen> {
  final _scroll = ScrollController();
  final List<Noticia> _noticias = [];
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
    _scroll.dispose();
    super.dispose();
  }

  void _alDesplazar() {
    if (_scroll.hasClients &&
        _scroll.position.pixels >= _scroll.position.maxScrollExtent - 300) {
      _cargar();
    }
  }

  Future<void> _cargar({bool reiniciar = false}) async {
    if (!reiniciar && (_cargandoMas || _noticias.length >= _total)) return;
    setState(() {
      if (reiniciar) {
        _cargando = _noticias.isEmpty;
        _error = null;
      } else {
        _cargandoMas = true;
      }
    });

    final pagina = reiniciar ? 1 : _pagina + 1;
    try {
      final r = await ComunidadService.noticias(pagina: pagina);
      if (!mounted) return;
      setState(() {
        if (reiniciar) _noticias.clear();
        _noticias.addAll(r.noticias);
        _total = r.total;
        _pagina = pagina;
      });
    } catch (e) {
      if (!mounted) return;
      if (_noticias.isEmpty) {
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

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Cargando();
    if (_error != null) {
      return ErrorReintentar(
        mensaje: _error!,
        onReintentar: () => _cargar(reiniciar: true),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _cargar(reiniciar: true),
      child: _noticias.isEmpty
          ? const EstadoVacio(
              icono: Icons.newspaper,
              mensaje: 'No hay noticias por ahora.',
            )
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView.builder(
                  controller: _scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: _noticias.length + (_cargandoMas ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i >= _noticias.length) {
                      return const Padding(
                        padding: EdgeInsets.all(16),
                        child: Cargando(),
                      );
                    }
                    return _TarjetaNoticia(noticia: _noticias[i]);
                  },
                ),
              ),
            ),
    );
  }
}

class _TarjetaNoticia extends StatelessWidget {
  final Noticia noticia;

  const _TarjetaNoticia({required this.noticia});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => NoticiaDetalleScreen(resumen: noticia),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (noticia.imagen != null) ImagenRed(url: noticia.imagen!),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    noticia.titulo,
                    style: tema.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    noticia.descripcion,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: tema.textTheme.bodyMedium?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    fechaCorta(noticia.fecha),
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.outline,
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
}
