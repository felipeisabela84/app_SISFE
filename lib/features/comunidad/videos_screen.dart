import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui_helpers.dart';
import 'comunidad_service.dart';
import 'formato.dart';
import 'publicacion_model.dart';
import 'widgets/piezas.dart';

/// Videos de facturación electrónica: miniatura y reproducción en YouTube.
class VideosScreen extends StatefulWidget {
  const VideosScreen({super.key});

  @override
  State<VideosScreen> createState() => _VideosScreenState();
}

class _VideosScreenState extends State<VideosScreen> {
  List<Video> _videos = [];
  bool _cargando = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _videos.isEmpty;
      _error = null;
    });
    try {
      final v = await ComunidadService.videos();
      if (!mounted) return;
      setState(() {
        _videos = v;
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
    if (_cargando) return const Cargando();
    if (_error != null && _videos.isEmpty) {
      return ErrorReintentar(mensaje: _error!, onReintentar: _cargar);
    }
    return RefreshIndicator(
      onRefresh: _cargar,
      child: _videos.isEmpty
          ? const EstadoVacio(
              icono: Icons.video_library,
              mensaje: 'No hay videos por ahora.',
            )
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: _videos.length,
                  itemBuilder: (context, i) => _TarjetaVideo(video: _videos[i]),
                ),
              ),
            ),
    );
  }
}

class _TarjetaVideo extends StatelessWidget {
  final Video video;

  const _TarjetaVideo({required this.video});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: () => abrirEnlace(context, video.url),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                ImagenRed(url: video.miniatura),
                const CircleAvatar(
                  radius: 26,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.play_arrow, color: Colors.white, size: 34),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                video.nombre,
                style: tema.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
