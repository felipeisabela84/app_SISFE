import 'package:material_ui/material_ui.dart';

import '../formato.dart';

/// Mensaje de error con botón para reintentar. Se puede deslizar para recargar.
class ErrorReintentar extends StatelessWidget {
  final String mensaje;
  final VoidCallback onReintentar;

  const ErrorReintentar({
    super.key,
    required this.mensaje,
    required this.onReintentar,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.cloud_off,
                  size: 56,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(height: 12),
                Text(mensaje, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: onReintentar,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Texto centrado para listas sin elementos.
class EstadoVacio extends StatelessWidget {
  final IconData icono;
  final String mensaje;

  const EstadoVacio({super.key, required this.icono, required this.mensaje});

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: c.maxHeight),
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icono, size: 56, color: esquema.outline),
                const SizedBox(height: 12),
                Text(
                  mensaje,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: esquema.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Avatar con la foto del autor o su inicial.
class AvatarAutor extends StatelessWidget {
  final String nombre;
  final String? fotoUrl;
  final double radio;

  const AvatarAutor({
    super.key,
    required this.nombre,
    this.fotoUrl,
    this.radio = 18,
  });

  @override
  Widget build(BuildContext context) {
    final foto = fotoUrl;
    return CircleAvatar(
      radius: radio,
      backgroundImage: foto == null ? null : NetworkImage(foto),
      // Si la foto no carga, queda la inicial.
      onBackgroundImageError: foto == null ? null : (e, s) {},
      child: foto == null ? Text(inicial(nombre)) : null,
    );
  }
}

/// Imagen de red con indicador de carga y respaldo si falla.
class ImagenRed extends StatelessWidget {
  final String url;
  final double proporcion;

  const ImagenRed({super.key, required this.url, this.proporcion = 16 / 9});

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final respaldo = ColoredBox(
      color: esquema.surfaceContainerHighest,
      child: Center(
        child: Icon(Icons.image_not_supported_outlined, color: esquema.outline),
      ),
    );
    return AspectRatio(
      aspectRatio: proporcion,
      child: url.isEmpty
          ? respaldo
          : Image.network(
              url,
              fit: BoxFit.cover,
              loadingBuilder: (context, hijo, progreso) => progreso == null
                  ? hijo
                  : ColoredBox(
                      color: esquema.surfaceContainerHighest,
                      child: const Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
              errorBuilder: (context, error, pila) => respaldo,
            ),
    );
  }
}
