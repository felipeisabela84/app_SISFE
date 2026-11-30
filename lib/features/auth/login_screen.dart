import 'package:material_ui/material_ui.dart';
import '../../core/widgets/pantalla_vacia.dart';

class LoginScreen extends StatelessWidget {
  const LoginScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: PantallaVacia('Login'));
}