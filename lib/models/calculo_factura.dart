double _n(dynamic v) => (v as num?)?.toDouble() ?? 0;
String _t(dynamic v) => v?.toString() ?? '';

class CalculoFactura {
  final double descuentos;
  final double subtotal;
  final double totalItbis;
  final double total;
  final bool validaParaEmitir;
  final List<String> avisos;
  final String envioDgii;

  CalculoFactura({
    required this.descuentos,
    required this.subtotal,
    required this.totalItbis,
    required this.total,
    required this.validaParaEmitir,
    required this.avisos,
    required this.envioDgii,
  });

  factory CalculoFactura.fromJson(Map<String, dynamic> json) {
    final c = json['calculo'] is Map
        ? json['calculo'] as Map<String, dynamic>
        : json;
    return CalculoFactura(
      descuentos: _n(c['descuentos']),
      subtotal: _n(c['subtotal']),
      totalItbis: _n(c['total_itbis']),
      total: _n(c['total']),
      validaParaEmitir: c['valida_para_emitir'] == true,
      avisos: (c['avisos'] as List? ?? []).map((a) => a.toString()).toList(),
      envioDgii: _t(c['envio_dgii']),
    );
  }
}