import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../models/usuario.dart';
import '../auth/change_password_screen.dart';
import '../comunidad/formato.dart';
import '../comunidad/widgets/piezas.dart';
import 'foto_service.dart';

/// Perfil del usuario: datos de la cuenta y foto (cámara o galería).
class PerfilScreen extends StatefulWidget {
  const PerfilScreen({super.key});

  @override
  State<PerfilScreen> createState() => _PerfilScreenState();
}

class _PerfilScreenState extends State<PerfilScreen> {
  Usuario? _usuario;
  String _ultimoLogin = '';
  bool _cargando = true;
  bool _subiendo = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = _usuario == null;
      _error = null;
    });
    try {
      final data = await ApiClient.get('/auth/me');
      final crudo = data['usuario'];
      if (!mounted) return;
      setState(() {
        _usuario = Usuario.fromJson(data);
        _ultimoLogin = crudo is Map
            ? (crudo['ultimo_login']?.toString() ?? '')
            : '';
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

  Future<void> _cambiarFoto() async {
    if (_subiendo) return;
    try {
      final ruta = await FotoService.elegir(context);
      if (ruta == null || !mounted) return;
      setState(() => _subiendo = true);
      await ApiClient.subirArchivo('/auth/me/foto', 'foto', ruta);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Foto actualizada')));
      await _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  Future<void> _quitarFoto() async {
    if (_subiendo) return;
    setState(() => _subiendo = true);
    try {
      await ApiClient.delete('/auth/me/foto');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Foto eliminada')));
      await _cargar();
    } catch (e) {
      if (mounted) mostrarError(context, e);
    } finally {
      if (mounted) setState(() => _subiendo = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Cargando();
    final u = _usuario;
    if (u == null) {
      return ErrorReintentar(
        mensaje: _error ?? 'No se pudo cargar tu perfil.',
        onReintentar: _cargar,
      );
    }
    final tema = Theme.of(context);
    return RefreshIndicator(
      onRefresh: _cargar,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              Center(child: _avatar(u)),
              const SizedBox(height: 12),
              Text(
                u.nombreCompleto,
                textAlign: TextAlign.center,
                style: tema.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                u.correo,
                textAlign: TextAlign.center,
                style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: const Text('Matrícula'),
                      subtitle: Text(u.matricula),
                    ),
                    if (_ultimoLogin.isNotEmpty)
                      ListTile(
                        leading: const Icon(Icons.history),
                        title: const Text('Último acceso'),
                        subtitle: Text(fechaHora(_ultimoLogin)),
                      ),
                    ListTile(
                      leading: const Icon(Icons.password),
                      title: const Text('Cambiar clave'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ChangePasswordScreen(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _subiendo ? null : _cambiarFoto,
                icon: const Icon(Icons.photo_camera),
                label: Text(
                  u.fotoUrl == null ? 'Agregar foto' : 'Cambiar foto',
                ),
              ),
              if (u.fotoUrl != null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _subiendo ? null : _quitarFoto,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Quitar foto'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _avatar(Usuario u) {
    return Stack(
      alignment: Alignment.center,
      children: [
        AvatarAutor(nombre: u.nombre, fotoUrl: u.fotoUrl, radio: 56),
        if (_subiendo)
          const CircleAvatar(
            radius: 56,
            backgroundColor: Colors.black45,
            child: CircularProgressIndicator(color: Colors.white),
          ),
      ],
    );
  }
}
