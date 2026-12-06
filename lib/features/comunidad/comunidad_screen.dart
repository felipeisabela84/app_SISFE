import 'package:material_ui/material_ui.dart';

import 'foro_screen.dart';
import 'noticias_screen.dart';
import 'videos_screen.dart';

/// Acceso único a la comunidad: noticias, videos y foro en pestañas.
/// También se puede abrir cada pantalla por separado desde el menú.
class ComunidadScreen extends StatelessWidget {
  const ComunidadScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 3,
      child: Column(
        children: [
          TabBar(
            tabs: [
              Tab(icon: Icon(Icons.newspaper), text: 'Noticias'),
              Tab(icon: Icon(Icons.video_library), text: 'Videos'),
              Tab(icon: Icon(Icons.forum), text: 'Foro'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [NoticiasScreen(), VideosScreen(), ForoScreen()],
            ),
          ),
        ],
      ),
    );
  }
}
