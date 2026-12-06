import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/ui_helpers.dart';
import '../estadisticas_model.dart';

enum _Vista { dias, meses, tipos }

/// Gráfico de barras de lo facturado: últimos 14 días, 12 meses o por tipo de e-CF.
class GraficoFacturacion extends StatefulWidget {
  final List<PuntoSerie> porDia;
  final List<PuntoSerie> porMes;
  final List<TotalPorTipo> porTipo;

  const GraficoFacturacion({
    super.key,
    required this.porDia,
    required this.porMes,
    required this.porTipo,
  });

  @override
  State<GraficoFacturacion> createState() => _GraficoFacturacionState();
}

class _Barra {
  final String etiqueta;
  final String detalle;
  final double valor;
  const _Barra(this.etiqueta, this.detalle, this.valor);
}

class _GraficoFacturacionState extends State<GraficoFacturacion> {
  static const _meses = [
    'Ene',
    'Feb',
    'Mar',
    'Abr',
    'May',
    'Jun',
    'Jul',
    'Ago',
    'Sep',
    'Oct',
    'Nov',
    'Dic',
  ];

  _Vista _vista = _Vista.dias;

  List<_Barra> get _barras {
    switch (_vista) {
      case _Vista.dias:
        final ultimos = widget.porDia.length > 14
            ? widget.porDia.sublist(widget.porDia.length - 14)
            : widget.porDia;
        return [
          for (final p in ultimos)
            _Barra(
              p.periodo.length >= 10 ? p.periodo.substring(8, 10) : p.periodo,
              '${p.periodo}\n${p.cantidad} fact.',
              p.total,
            ),
        ];
      case _Vista.meses:
        return [
          for (final p in widget.porMes)
            _Barra(
              _etiquetaMes(p.periodo),
              '${p.periodo}\n${p.cantidad} fact.',
              p.total,
            ),
        ];
      case _Vista.tipos:
        return [
          for (final t in widget.porTipo)
            _Barra(
              'E${t.tipoEcf}',
              '${t.nombre}\n${t.cantidad} fact.',
              t.total,
            ),
        ];
    }
  }

  String _etiquetaMes(String periodo) {
    final m = periodo.length >= 7
        ? int.tryParse(periodo.substring(5, 7))
        : null;
    return (m != null && m >= 1 && m <= 12) ? _meses[m - 1] : periodo;
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final barras = _barras;
    final maximo = barras.fold<double>(0, (m, b) => b.valor > m ? b.valor : m);
    final hayDatos = maximo > 0;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Facturación',
              style: tema.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<_Vista>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: _Vista.dias, label: Text('14 días')),
                  ButtonSegment(value: _Vista.meses, label: Text('Meses')),
                  ButtonSegment(value: _Vista.tipos, label: Text('Tipo')),
                ],
                selected: {_vista},
                onSelectionChanged: (s) => setState(() => _vista = s.first),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: hayDatos
                  ? _grafico(context, barras, maximo)
                  : Center(
                      child: Text(
                        'Sin facturación en este período',
                        style: tema.textTheme.bodyMedium?.copyWith(
                          color: tema.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _grafico(BuildContext context, List<_Barra> barras, double maximo) {
    final esquema = Theme.of(context).colorScheme;
    final estiloEje = Theme.of(context).textTheme.labelSmall
        ?.copyWith(color: esquema.onSurfaceVariant, fontSize: 10);

    return BarChart(
      BarChartData(
        maxY: maximo * 1.15,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          leftTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 22,
              getTitlesWidget: (valor, meta) {
                final i = valor.toInt();
                if (i < 0 || i >= barras.length) return const SizedBox();
                return SideTitleWidget(
                  meta: meta,
                  child: Text(barras[i].etiqueta, style: estiloEje),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => esquema.inverseSurface,
            getTooltipItem: (grupo, indice, barra, rodIndex) {
              final b = barras[grupo.x];
              return BarTooltipItem(
                '${b.detalle}\n${dinero(b.valor)}',
                TextStyle(
                  color: esquema.onInverseSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        barGroups: [
          for (var i = 0; i < barras.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: barras[i].valor,
                  width: barras.length > 8 ? 12 : 28,
                  color: esquema.primary,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(4),
                  ),
                  backDrawRodData: BackgroundBarChartRodData(
                    show: true,
                    toY: maximo * 1.15,
                    color: esquema.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
