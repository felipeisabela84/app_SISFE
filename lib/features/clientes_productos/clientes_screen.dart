
import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../models/cliente.dart';

class ClientesScreen extends StatefulWidget {
  const ClientesScreen({super.key});

  @override
  State<ClientesScreen> createState() => _ClientesScreenState();
}

class _ClientesScreenState extends State<ClientesScreen> {
  late Future<List<Cliente>> _clientesFuture;
  final TextEditingController _buscarController = TextEditingController();
  String _filtro = '';

  @override
  void initState() {
    super.initState();
    _clientesFuture = _cargarClientes();
    _buscarController.addListener(() {
      setState(() => _filtro = _buscarController.text.toLowerCase().trim());
    });
  }

  @override
  void dispose() {
    _buscarController.dispose();
    super.dispose();
  }

  Future<List<Cliente>> _cargarClientes() async {
  final data = await ApiClient.get('/clientes');

  debugPrint('========== RESPUESTA CLIENTES ==========');
  debugPrint(data.toString());
  debugPrint('========================================');

  final lista = data['clientes'] as List? ?? [];

  debugPrint('TOTAL DE CLIENTES RECIBIDOS: ${lista.length}');

  return lista
      .map((item) => Cliente.fromJson(
            Map<String, dynamic>.from(item as Map),
          ))
      .toList();
}

  void _recargar() {
    setState(() {
      _clientesFuture = _cargarClientes();
    });
  }

  List<Cliente> _filtrar(List<Cliente> clientes) {
    if (_filtro.isEmpty) return clientes;

    return clientes.where((cliente) {
      return cliente.nombre.toLowerCase().contains(_filtro) ||
          cliente.rnc.toLowerCase().contains(_filtro) ||
          cliente.nombreComercial.toLowerCase().contains(_filtro) ||
          cliente.telefono.toLowerCase().contains(_filtro);
    }).toList();
  }

  Future<void> _abrirFormulario({Cliente? cliente}) async {
    final datos = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => FormularioCliente(cliente: cliente),
    );

    if (datos == null || !mounted) return;

    try {
      if (cliente == null) {
        await ApiClient.post('/clientes', datos);
      } else {
        await ApiClient.put('/clientes/${cliente.id}', datos);
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            cliente == null
                ? 'Cliente registrado correctamente'
                : 'Cliente actualizado correctamente',
          ),
        ),
      );

      _recargar();
    } on ApiException catch (e) {
      _mostrarError(e.mensaje);
    } catch (e) {
      _mostrarError('No se pudo guardar el cliente: $e');
    }
  }

  Future<void> _eliminarCliente(Cliente cliente) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Eliminar cliente'),
        content: Text(
          '¿Seguro que deseas eliminar a ${cliente.nombre}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    try {
      await ApiClient.delete('/clientes/${cliente.id}');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cliente eliminado correctamente')),
      );

      _recargar();
    } on ApiException catch (e) {
      _mostrarError(e.mensaje);
    } catch (e) {
      _mostrarError('No se pudo eliminar el cliente: $e');
    }
  }

  void _mostrarError(String mensaje) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(mensaje),
        backgroundColor: Theme.of(context).colorScheme.error,
      ),
    );
  }

  void _mostrarDetalle(Cliente cliente) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(cliente.nombre),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _dato('RNC', cliente.rnc),
              _dato('Nombre comercial', cliente.nombreComercial),
              _dato('Teléfono', cliente.telefono),
              _dato('Correo', cliente.correo),
              _dato('Dirección', cliente.direccion),
              _dato('Provincia', cliente.provincia),
              _dato('Municipio', cliente.municipio),
              _dato('Notas', cliente.notas),
              if (cliente.latitud != null)
                _dato('Latitud', cliente.latitud.toString()),
              if (cliente.longitud != null)
                _dato('Longitud', cliente.longitud.toString()),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  Widget _dato(String titulo, String valor) {
    if (valor.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            titulo,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          Text(valor),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _buscarController,
              decoration: InputDecoration(
                hintText: 'Buscar por nombre, RNC o teléfono',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  tooltip: 'Limpiar búsqueda',
                  icon: const Icon(Icons.clear),
                  onPressed: () => _buscarController.clear(),
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Cliente>>(
              future: _clientesFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.cloud_off, size: 48),
                          const SizedBox(height: 12),
                          const Text('No se pudieron cargar los clientes'),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: _recargar,
                            icon: const Icon(Icons.refresh),
                            label: const Text('Reintentar'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final clientes = _filtrar(snapshot.data ?? []);

                if (clientes.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.people_outline, size: 56),
                        const SizedBox(height: 12),
                        Text(
                          _filtro.isEmpty
                              ? 'Todavía no tienes clientes registrados'
                              : 'No se encontraron clientes',
                        ),
                        if (_filtro.isEmpty) ...[
                          const SizedBox(height: 8),
                          const Text('Pulsa + para registrar uno'),
                        ],
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => _recargar(),
                  child: ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 90),
                    itemCount: clientes.length,
                    itemBuilder: (context, index) {
                      final cliente = clientes[index];

                      return Card(
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        child: ListTile(
                          leading: CircleAvatar(
                            child: Text(
                              cliente.nombre.isEmpty
                                  ? '?'
                                  : cliente.nombre[0].toUpperCase(),
                            ),
                          ),
                          title: Text(
                            cliente.nombre,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            'RNC: ${cliente.rnc}\n'
                            '${cliente.telefono.isEmpty ? "Sin teléfono" : cliente.telefono}',
                          ),
                          isThreeLine: true,
                          onTap: () => _mostrarDetalle(cliente),
                          trailing: PopupMenuButton<String>(
                            onSelected: (opcion) {
                              if (opcion == 'editar') {
                                _abrirFormulario(cliente: cliente);
                              } else if (opcion == 'eliminar') {
                                _eliminarCliente(cliente);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'editar',
                                child: ListTile(
                                  leading: Icon(Icons.edit),
                                  title: Text('Editar'),
                                ),
                              ),
                              PopupMenuItem(
                                value: 'eliminar',
                                child: ListTile(
                                  leading: Icon(Icons.delete_outline),
                                  title: Text('Eliminar'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _abrirFormulario(),
        icon: const Icon(Icons.person_add),
        label: const Text('Nuevo cliente'),
      ),
    );
  }
}

class FormularioCliente extends StatefulWidget {
  final Cliente? cliente;

  const FormularioCliente({super.key, this.cliente});

  @override
  State<FormularioCliente> createState() => _FormularioClienteState();
}

class _FormularioClienteState extends State<FormularioCliente> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nombre;
  late final TextEditingController _rnc;
  late final TextEditingController _comercial;
  late final TextEditingController _telefono;
  late final TextEditingController _correo;
  late final TextEditingController _direccion;
  late final TextEditingController _provincia;
  late final TextEditingController _municipio;
  late final TextEditingController _latitud;
  late final TextEditingController _longitud;
  late final TextEditingController _notas;

  bool _consultandoRnc = false;

  @override
  void initState() {
    super.initState();

    final c = widget.cliente;

    _nombre = TextEditingController(text: c?.nombre ?? '');
    _rnc = TextEditingController(text: c?.rnc ?? '');
    _comercial = TextEditingController(text: c?.nombreComercial ?? '');
    _telefono = TextEditingController(text: c?.telefono ?? '');
    _correo = TextEditingController(text: c?.correo ?? '');
    _direccion = TextEditingController(text: c?.direccion ?? '');
    _provincia = TextEditingController(text: c?.provincia ?? '');
    _municipio = TextEditingController(text: c?.municipio ?? '');
    _latitud = TextEditingController(text: c?.latitud?.toString() ?? '');
    _longitud = TextEditingController(text: c?.longitud?.toString() ?? '');
    _notas = TextEditingController(text: c?.notas ?? '');
  }

  @override
  void dispose() {
    _nombre.dispose();
    _rnc.dispose();
    _comercial.dispose();
    _telefono.dispose();
    _correo.dispose();
    _direccion.dispose();
    _provincia.dispose();
    _municipio.dispose();
    _latitud.dispose();
    _longitud.dispose();
    _notas.dispose();
    super.dispose();
  }

  Future<void> _consultarRnc() async {
    final rnc = _rnc.text.trim();

    if (rnc.isEmpty) {
      _mensaje('Escribe un RNC para consultarlo');
      return;
    }

    setState(() => _consultandoRnc = true);

    try {
      final respuesta = await ApiClient.get('/rnc/$rnc');
      final contribuyente =
          Map<String, dynamic>.from(respuesta['contribuyente'] ?? {});

      if (contribuyente.isEmpty) {
        _mensaje('No se encontraron datos para ese RNC');
        return;
      }

      _nombre.text = contribuyente['nombre']?.toString() ?? _nombre.text;
      _comercial.text =
          contribuyente['nombre_comercial']?.toString() ?? _comercial.text;

      _mensaje('Datos del contribuyente encontrados');
    } on ApiException catch (e) {
      _mensaje(e.mensaje);
    } catch (e) {
      _mensaje('No se pudo consultar el RNC: $e');
    } finally {
      if (mounted) {
        setState(() => _consultandoRnc = false);
      }
    }
  }

  void _mensaje(String mensaje) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensaje)),
    );
  }

  void _guardar() {
    if (!_formKey.currentState!.validate()) return;

    final datos = <String, dynamic>{
      'nombre': _nombre.text.trim(),
      'rnc': _rnc.text.trim(),
      'nombre_comercial': _comercial.text.trim(),
      'telefono': _telefono.text.trim(),
      'correo': _correo.text.trim(),
      'direccion': _direccion.text.trim(),
      'provincia': _provincia.text.trim(),
      'municipio': _municipio.text.trim(),
      'latitud': double.tryParse(_latitud.text.trim()),
      'longitud': double.tryParse(_longitud.text.trim()),
      'notas': _notas.text.trim(),
    };

    Navigator.pop(context, datos);
  }

  Widget _campo(
    String etiqueta,
    TextEditingController controller, {
    TextInputType tipo = TextInputType.text,
    String? Function(String?)? validar,
    int lineas = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: tipo,
        maxLines: lineas,
        validator: validar,
        decoration: InputDecoration(
          labelText: etiqueta,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editando = widget.cliente != null;

    return AlertDialog(
      title: Text(editando ? 'Editar cliente' : 'Nuevo cliente'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _campo(
                  'RNC',
                  _rnc,
                  tipo: TextInputType.number,
                  validar: (v) =>
                      v == null || v.trim().isEmpty ? 'El RNC es obligatorio' : null,
                ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _consultandoRnc ? null : _consultarRnc,
                    icon: _consultandoRnc
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                    label: const Text('Consultar RNC en DGII'),
                  ),
                ),
                const SizedBox(height: 12),
                _campo(
                  'Nombre o razón social',
                  _nombre,
                  validar: (v) => v == null || v.trim().isEmpty
                      ? 'El nombre es obligatorio'
                      : null,
                ),
                _campo('Nombre comercial', _comercial),
                _campo('Teléfono', _telefono, tipo: TextInputType.phone),
                _campo('Correo electrónico', _correo,
                    tipo: TextInputType.emailAddress),
                _campo('Dirección', _direccion),
                _campo('Código de provincia', _provincia),
                _campo('Código de municipio', _municipio),
                _campo('Latitud', _latitud,
                    tipo: const TextInputType.numberWithOptions(decimal: true, signed: true)),
                _campo('Longitud', _longitud,
                    tipo: const TextInputType.numberWithOptions(decimal: true, signed: true)),
                _campo('Notas', _notas, lineas: 3),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _guardar,
          icon: const Icon(Icons.save),
          label: Text(editando ? 'Guardar cambios' : 'Registrar'),
        ),
      ],
    );
  }
}
