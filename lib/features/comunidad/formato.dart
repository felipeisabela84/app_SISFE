import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/widgets/ui_helpers.dart';

const _meses = [
  'ene',
  'feb',
  'mar',
  'abr',
  'may',
  'jun',
  'jul',
  'ago',
  'sep',
  'oct',
  'nov',
  'dic',
];

DateTime? _leer(String iso) => DateTime.tryParse(iso)?.toLocal();

/// `2026-11-30T13:05:31` → `30 nov 2026`.
String fechaCorta(String iso) {
  final d = _leer(iso);
  return d == null ? '' : '${d.day} ${_meses[d.month - 1]} ${d.year}';
}

/// `2026-11-23T08:42:30-04:00` → `23 nov 2026, 8:42 a. m.`
String fechaHora(String iso) {
  final d = _leer(iso);
  if (d == null) return '';
  final hora = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minuto = d.minute.toString().padLeft(2, '0');
  final jornada = d.hour < 12 ? 'a. m.' : 'p. m.';
  return '${fechaCorta(iso)}, $hora:$minuto $jornada';
}

String inicial(String nombre) {
  final t = nombre.trim();
  return t.isEmpty ? '?' : t[0].toUpperCase();
}

/// Abre [url] en el navegador o en la app correspondiente (p. ej. YouTube).
Future<void> abrirEnlace(BuildContext context, String url) async {
  var abierto = false;
  try {
    abierto =
        url.isNotEmpty &&
        await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  } catch (_) {
    abierto = false;
  }
  if (!abierto && context.mounted) {
    mostrarError(context, 'No se pudo abrir el enlace.');
  }
}
