import 'package:material_ui/material_ui.dart';

class PantallaVacia extends StatelessWidget {
  final String titulo;
  const PantallaVacia(this.titulo, {super.key});

  @override
  Widget build(BuildContext context) => Center(
        child: Text('Pantalla: $titulo',
            style: Theme.of(context).textTheme.titleLarge),
      );
}