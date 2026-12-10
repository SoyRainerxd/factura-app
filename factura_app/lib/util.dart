// Rainer Cruz - matricula 2025-0061
import 'package:intl/intl.dart';
import 'config.dart';

/// Primer valor no nulo entre varias claves posibles.
dynamic pick(Map? m, List<String> keys) {
  if (m == null) return null;
  for (final k in keys) {
    final v = m[k];
    if (v != null && v.toString().isNotEmpty) return v;
  }
  return null;
}

/// Busca la clave en el mapa y, si no esta, en mapas anidados.
dynamic deepPick(dynamic m, List<String> keys, [int depth = 0]) {
  if (m is! Map || depth > 3) return null;
  final v = pick(m, keys);
  if (v != null) return v;
  for (final e in m.values) {
    if (e is Map) {
      final r = deepPick(e, keys, depth + 1);
      if (r != null) return r;
    }
  }
  return null;
}

/// Extrae la lista de una respuesta {ok:true, <algo>: [...]}.
List<Map<String, dynamic>> asList(Map<String, dynamic> resp) {
  dynamic list;
  for (final k in ['datos', 'items', 'data', 'resultados', 'lista']) {
    if (resp[k] is List) {
      list = resp[k];
      break;
    }
  }
  list ??= resp.values.firstWhere((v) => v is List, orElse: () => <dynamic>[]);
  return (list as List)
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

double toNum(dynamic v) {
  if (v is num) return v.toDouble();
  return double.tryParse(v?.toString().replaceAll(',', '') ?? '') ?? 0;
}

String money(dynamic v) =>
    'RD\$ ${NumberFormat('#,##0.00', 'en_US').format(toNum(v))}';

String absUrl(String? u) {
  if (u == null || u.isEmpty) return '';
  if (u.startsWith('http')) return u;
  return u.startsWith('/') ? '$kHost$u' : '$kHost/$u';
}

String title(Map m) =>
    (pick(m, ['nombre', 'razon_social', 'titulo', 'descripcion', 'name']) ?? 'Sin nombre').toString();

String? validEmail(String? v) {
  if (v == null || v.trim().isEmpty) return 'Obligatorio';
  final ok = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v.trim());
  return ok ? null : 'Correo invalido';
}

String? validPass(String? v) {
  if (v == null || v.isEmpty) return 'Obligatorio';
  if (v.length < 8) return 'Minimo 8 caracteres';
  return null;
}

String? notEmpty(String? v) =>
    (v == null || v.trim().isEmpty) ? 'Obligatorio' : null;
