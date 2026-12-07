import 'package:material_ui/material_ui.dart';

import '../../core/api_client.dart';
import '../../core/widgets/ui_helpers.dart';
import '../../models/calculo_factura.dart';

/// Pide a la API los totales de la factura (`POST /facturas/calcular`) antes
/// de emitirla. No toca la DGII ni consume NCF.
/// Si falla, muestra el error de la API y devuelve `null`.
Future<CalculoFactura?> calcularAntesDeEmitir(
  BuildContext context,
  Map<String, dynamic> cuerpo,
) async {
  try {
    final data = await ApiClient.post('/facturas/calcular', cuerpo);
    return CalculoFactura.fromJson(data);
  } catch (e) {
    if (context.mounted) mostrarError(context, e);
    return null;
  }
}
