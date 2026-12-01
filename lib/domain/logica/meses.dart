import '../entidades.dart';

class GrupoMes {
  GrupoMes(this.anio, this.mes, this.archivos);
  final int anio, mes;
  final List<ArchivoMedio> archivos;
  int get bytes => archivos.fold(0, (s, a) => s + a.tamano);
}

/// Agrupa por mes (del más reciente al más antiguo).
List<GrupoMes> agruparPorMes(Iterable<ArchivoMedio> archivos) {
  final m = <int, List<ArchivoMedio>>{};
  for (final a in archivos) {
    m.putIfAbsent(a.fecha.year * 100 + a.fecha.month, () => []).add(a);
  }
  final claves = m.keys.toList()..sort((a, b) => b.compareTo(a));
  return [
    for (final k in claves)
      GrupoMes(k ~/ 100, k % 100, m[k]!..sort((a, b) => b.fecha.compareTo(a.fecha))),
  ];
}

/// Fecha de corte "hace N meses" (para videos antiguos).
DateTime haceMeses(DateTime ahora, int meses) {
  var anio = ahora.year, mes = ahora.month - meses;
  while (mes <= 0) {
    mes += 12;
    anio--;
  }
  final ultimoDia = DateTime(anio, mes + 1, 0).day;
  return DateTime(anio, mes, ahora.day > ultimoDia ? ultimoDia : ahora.day);
}
