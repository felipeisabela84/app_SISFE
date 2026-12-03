
import 'package:material_ui/material_ui.dart';
import '../../core/api_client.dart';

class ProductosScreen extends StatefulWidget {
  const ProductosScreen({super.key});

  @override
  State<ProductosScreen> createState() => _ProductosScreenState();
}

class _ProductosScreenState extends State<ProductosScreen> {
  List<Map<String, dynamic>> productos = [];
  List<String> categorias = [];

  bool cargando = true;
  String busqueda = '';

  @override
  void initState() {
    super.initState();
    cargarProductos();
  }

  // =========================
  // CARGAR PRODUCTOS
  // =========================

  Future<void> cargarProductos() async {
    if (!mounted) return;

    setState(() => cargando = true);

    try {
      final data = await ApiClient.get(
        '/productos?por_pagina=100',
      );

      final lista = data['productos'] as List? ?? [];
      final cats = data['categorias'] as List? ?? [];

      if (!mounted) return;

      setState(() {
        productos = lista
            .map((e) => Map<String, dynamic>.from(e as Map))
            .toList();

        categorias = cats.map((e) => e.toString()).toList();
        cargando = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => cargando = false);
      mensaje('Error al cargar productos: $e', error: true);
    }
  }

  // =========================
  // MENSAJES
  // =========================

  void mensaje(String texto, {bool error = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(texto),
        backgroundColor: error ? Colors.red : Colors.green,
      ),
    );
  }

  // =========================
  // BÚSQUEDA
  // =========================

  List<Map<String, dynamic>> get productosFiltrados {
    final texto = busqueda.toLowerCase();

    return productos.where((p) {
      return (p['nombre'] ?? '')
              .toString()
              .toLowerCase()
              .contains(texto) ||
          (p['categoria'] ?? '')
              .toString()
              .toLowerCase()
              .contains(texto) ||
          (p['codigo'] ?? '')
              .toString()
              .toLowerCase()
              .contains(texto);
    }).toList();
  }

  // =========================
  // FORMULARIO
  // =========================

  Future<void> formularioProducto({
    Map<String, dynamic>? producto,
  }) async {
    final resultado = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProductoFormulario(
        producto: producto,
        categorias: categorias,
      ),
    );

    if (!mounted) return;

    if (resultado == true) {
      mensaje(
        producto == null
            ? 'Producto registrado correctamente'
            : 'Producto actualizado correctamente',
      );

      await cargarProductos();
    }
  }

  // =========================
  // ELIMINAR PRODUCTO
  // =========================

  Future<void> eliminarProducto(
    Map<String, dynamic> producto,
  ) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Eliminar producto'),
        content: Text(
          '¿Seguro que deseas eliminar "${producto['nombre']}"?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.red,
            ),
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    try {
      await ApiClient.delete(
        '/productos/${producto['id']}',
      );

      if (!mounted) return;

      mensaje('Producto eliminado correctamente');
      await cargarProductos();
    } catch (e) {
      if (!mounted) return;

      mensaje('No se pudo eliminar: $e', error: true);
    }
  }

  // =========================
  // FORMATO DE MONEDA
  // =========================

  String moneda(dynamic valor) {
    final numero = double.tryParse(valor.toString()) ?? 0;

    return 'RD\$${numero.toStringAsFixed(2)}';
  }

  // =========================
  // TARJETA DE PRODUCTO
  // =========================

  Widget tarjetaProducto(Map<String, dynamic> p) {
    final activo = p['activo'] != false;

    return Card(
      margin: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 65,
                height: 65,
                color: Colors.grey.shade200,
                child: p['imagen_url'] != null &&
                        p['imagen_url'].toString().startsWith('http')
                    ? Image.network(
                        p['imagen_url'],
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          return const Icon(
                            Icons.inventory_2,
                            size: 32,
                          );
                        },
                      )
                    : const Icon(
                        Icons.inventory_2,
                        size: 32,
                      ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p['nombre']?.toString() ?? 'Sin nombre',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  if ((p['codigo'] ?? '').toString().isNotEmpty)
                    Text('Código: ${p['codigo']}'),
                  Text(
                    p['categoria']?.toString() ?? 'Sin categoría',
                  ),
                  const SizedBox(height: 5),
                  Text(
                    moneda(p['precio']),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Con ITBIS: ${moneda(p['precio_con_itbis'])}',
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(
                        activo
                            ? Icons.check_circle
                            : Icons.cancel,
                        size: 15,
                        color: activo ? Colors.green : Colors.red,
                      ),
                      const SizedBox(width: 4),
                      Text(activo ? 'Activo' : 'Inactivo'),
                      const SizedBox(width: 10),
                      Text(
                        p['unidad_nombre']?.toString() ?? '',
                        style: const TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'editar') {
                  formularioProducto(producto: p);
                } else if (v == 'eliminar') {
                  eliminarProducto(p);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'editar',
                  child: Text('Editar'),
                ),
                PopupMenuItem(
                  value: 'eliminar',
                  child: Text('Eliminar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // =========================
  // PANTALLA PRINCIPAL
  // =========================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Productos'),
        actions: [
          IconButton(
            onPressed: cargarProductos,
            icon: const Icon(Icons.refresh),
            tooltip: 'Actualizar',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => formularioProducto(),
        icon: const Icon(Icons.add),
        label: const Text('Nuevo producto'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) {
                setState(() => busqueda = v);
              },
              decoration: InputDecoration(
                hintText: 'Buscar productos...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: busqueda.isEmpty
                    ? null
                    : IconButton(
                        onPressed: () {
                          setState(() => busqueda = '');
                        },
                        icon: const Icon(Icons.close),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          Expanded(
            child: cargando
                ? const Center(
                    child: CircularProgressIndicator(),
                  )
                : productosFiltrados.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.inventory_2_outlined,
                              size: 65,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              busqueda.isEmpty
                                  ? 'Todavía no tienes productos registrados'
                                  : 'No se encontraron productos',
                            ),
                            const SizedBox(height: 12),
                            if (busqueda.isEmpty)
                              FilledButton.icon(
                                onPressed: () => formularioProducto(),
                                icon: const Icon(Icons.add),
                                label: const Text('Registrar producto'),
                              ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: cargarProductos,
                        child: ListView.builder(
                          padding: const EdgeInsets.only(
                            bottom: 90,
                          ),
                          itemCount: productosFiltrados.length,
                          itemBuilder: (_, index) {
                            return tarjetaProducto(
                              productosFiltrados[index],
                            );
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

// =====================================================
// FORMULARIO INDEPENDIENTE DE PRODUCTOS
// =====================================================

class ProductoFormulario extends StatefulWidget {
  final Map<String, dynamic>? producto;
  final List<String> categorias;

  const ProductoFormulario({
    super.key,
    this.producto,
    required this.categorias,
  });

  @override
  State<ProductoFormulario> createState() =>
      _ProductoFormularioState();
}

class _ProductoFormularioState extends State<ProductoFormulario> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController nombre;
  late final TextEditingController codigo;
  late final TextEditingController descripcion;
  late final TextEditingController categoria;
  late final TextEditingController precio;
  late final TextEditingController itbis;
  late final TextEditingController unidad;
  late final TextEditingController imagen;

  late int bienServicio;
  late String tipo;
  late bool activo;

  bool guardando = false;

  bool get editar => widget.producto != null;

  @override
  void initState() {
    super.initState();

    final p = widget.producto;

    nombre = TextEditingController(
      text: p?['nombre']?.toString() ?? '',
    );

    codigo = TextEditingController(
      text: p?['codigo']?.toString() ?? '',
    );

    descripcion = TextEditingController(
      text: p?['descripcion']?.toString() ?? '',
    );

    categoria = TextEditingController(
      text: p?['categoria']?.toString() ?? '',
    );

    precio = TextEditingController(
      text: p?['precio']?.toString() ?? '',
    );

    itbis = TextEditingController(
      text: p?['tasa_itbis']?.toString() ?? '18',
    );

    unidad = TextEditingController(
      text: p?['unidad_medida']?.toString() ?? '47',
    );

    imagen = TextEditingController(
      text: p?['imagen_url']?.toString() ?? '',
    );

    bienServicio =
        int.tryParse(p?['bien_servicio']?.toString() ?? '1') ?? 1;

    if (bienServicio != 1 && bienServicio != 2) {
      bienServicio = 1;
    }

    tipo = p?['tipo']?.toString() ?? 'producto';

    if (tipo != 'producto' && tipo != 'servicio') {
      tipo = 'producto';
    }

    activo = p?['activo'] != false;
  }

  @override
  void dispose() {
    nombre.dispose();
    codigo.dispose();
    descripcion.dispose();
    categoria.dispose();
    precio.dispose();
    itbis.dispose();
    unidad.dispose();
    imagen.dispose();

    super.dispose();
  }

  // =========================
  // CÁLCULO ITBIS
  // =========================

  double calcularTotal() {
    final p = double.tryParse(precio.text) ?? 0;
    final t = double.tryParse(itbis.text) ?? 0;

    return p * (1 + t / 100);
  }

  String moneda(double valor) {
    return 'RD\$${valor.toStringAsFixed(2)}';
  }

  // =========================
  // GUARDAR PRODUCTO
  // =========================

  Future<void> guardarProducto() async {
    if (guardando) return;

    if (!formKey.currentState!.validate()) return;

    setState(() => guardando = true);

    final cuerpo = <String, dynamic>{
      'nombre': nombre.text.trim(),
      'precio': double.parse(precio.text),
      'tasa_itbis': double.parse(itbis.text),
      'bien_servicio': bienServicio,
      'tipo': tipo,
      'activo': activo,
      'unidad_medida': int.tryParse(unidad.text) ?? 47,
      'imagen_url': imagen.text.trim(),
    };

    if (codigo.text.trim().isNotEmpty) {
      cuerpo['codigo'] = codigo.text.trim();
    }

    if (descripcion.text.trim().isNotEmpty) {
      cuerpo['descripcion'] = descripcion.text.trim();
    }

    if (categoria.text.trim().isNotEmpty) {
      cuerpo['categoria'] = categoria.text.trim();
    }

    try {
      if (editar) {
        await ApiClient.put(
          '/productos/${widget.producto!['id']}',
          cuerpo,
        );
      } else {
        await ApiClient.post(
          '/productos',
          cuerpo,
        );
      }

      if (!mounted) return;

      // El formulario devuelve true a la pantalla principal.
      // La pantalla principal se encarga de actualizar la lista.
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;

      setState(() => guardando = false);

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('No se pudo guardar: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // =========================
  // INTERFAZ DEL FORMULARIO
  // =========================

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        editar ? 'Editar producto' : 'Nuevo producto',
      ),
      content: SizedBox(
        width: 450,
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nombre,
                  decoration: const InputDecoration(
                    labelText: 'Nombre *',
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) {
                      return 'Escribe el nombre';
                    }
                    return null;
                  },
                ),

                TextFormField(
                  controller: codigo,
                  decoration: const InputDecoration(
                    labelText: 'Código (opcional)',
                  ),
                ),

                TextFormField(
                  controller: descripcion,
                  decoration: const InputDecoration(
                    labelText: 'Descripción (opcional)',
                  ),
                  maxLines: 2,
                ),

                TextFormField(
                  controller: categoria,
                  decoration: InputDecoration(
                    labelText: 'Categoría (opcional)',
                    hintText: 'Ej. Alimentos',
                    suffixIcon: widget.categorias.isEmpty
                        ? null
                        : PopupMenuButton<String>(
                            icon: const Icon(Icons.arrow_drop_down),
                            onSelected: (v) {
                              categoria.text = v;
                            },
                            itemBuilder: (_) {
                              return widget.categorias
                                  .map(
                                    (c) => PopupMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList();
                            },
                          ),
                  ),
                ),

                TextFormField(
                  controller: precio,
                  keyboardType:
                      const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Precio sin ITBIS *',
                    prefixText: 'RD\$ ',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');

                    if (n == null || n < 0) {
                      return 'Precio inválido';
                    }

                    return null;
                  },
                ),

                TextFormField(
                  controller: itbis,
                  keyboardType:
                      const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Tasa ITBIS (%) *',
                  ),
                  onChanged: (_) => setState(() {}),
                  validator: (v) {
                    final n = double.tryParse(v ?? '');

                    if (n == null || n < 0 || n > 100) {
                      return 'ITBIS inválido';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                Card(
                  color: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      mainAxisAlignment:
                          MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Precio con ITBIS:',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          moneda(calcularTotal()),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                TextFormField(
                  controller: unidad,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Unidad de medida (ID)',
                    helperText: 'Ej. 47 = Unidad',
                  ),
                  validator: (v) {
                    final n = int.tryParse(v ?? '');

                    if (n == null || n <= 0) {
                      return 'Introduce un ID de unidad válido';
                    }

                    return null;
                  },
                ),

                DropdownButtonFormField<int>(
                  initialValue: bienServicio,
                  decoration: const InputDecoration(
                    labelText: 'Bien o servicio',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 1,
                      child: Text('Producto / Bien'),
                    ),
                    DropdownMenuItem(
                      value: 2,
                      child: Text('Servicio'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => bienServicio = v);
                    }
                  },
                ),

                DropdownButtonFormField<String>(
                  initialValue: tipo,
                  decoration: const InputDecoration(
                    labelText: 'Tipo',
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'producto',
                      child: Text('Producto'),
                    ),
                    DropdownMenuItem(
                      value: 'servicio',
                      child: Text('Servicio'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) {
                      setState(() => tipo = v);
                    }
                  },
                ),

                TextFormField(
                  controller: imagen,
                  decoration: const InputDecoration(
                    labelText: 'URL de imagen (opcional)',
                    hintText: 'https://...',
                  ),
                  keyboardType: TextInputType.url,
                ),

                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Producto activo'),
                  value: activo,
                  onChanged: (v) {
                    setState(() => activo = v);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: guardando
              ? null
              : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: guardando ? null : guardarProducto,
          child: guardando
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                  ),
                )
              : Text(editar ? 'Guardar cambios' : 'Registrar'),
        ),
      ],
    );
  }
}
