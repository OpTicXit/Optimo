/// Historial de batería: una muestra cada 15 minutos (lo registra Android con WorkManager).
library;

class MuestraBateria {
  const MuestraBateria(this.fecha, this.nivel, this.temperaturaC, this.cargando);
  final DateTime fecha;
  final int nivel;
  final double temperaturaC;
  final bool cargando;
}

/// Cada línea: "milisegundos,nivel,temperatura en décimas,1 si carga". Ignora líneas dañadas.
List<MuestraBateria> leerHistorial(String csv) {
  final r = <MuestraBateria>[];
  for (final l in csv.split('\n')) {
    final p = l.trim().split(',');
    if (p.length < 4) continue;
    final ms = int.tryParse(p[0]), nivel = int.tryParse(p[1]), temp = int.tryParse(p[2]);
    if (ms == null || nivel == null || temp == null || nivel < 0 || nivel > 100) continue;
    r.add(MuestraBateria(DateTime.fromMillisecondsSinceEpoch(ms), nivel, temp / 10, p[3] == '1'));
  }
  return r..sort((a, b) => a.fecha.compareTo(b.fecha));
}

List<MuestraBateria> desde(List<MuestraBateria> m, DateTime inicio) => [for (final x in m) if (!x.fecha.isBefore(inicio)) x];

/// Promedio de % que baja por hora sin cargar. Solo cuenta tramos seguidos (sin huecos de más de
/// 45 min, que pasan si el teléfono estuvo apagado). null con menos de una hora de datos.
double? consumoPorHora(List<MuestraBateria> m) {
  var bajado = 0, minutos = 0;
  for (var i = 1; i < m.length; i++) {
    final a = m[i - 1], b = m[i];
    final min = b.fecha.difference(a.fecha).inMinutes;
    if (a.cargando || b.cargando || min <= 0 || min > 45 || b.nivel > a.nivel) continue;
    bajado += a.nivel - b.nivel;
    minutos += min;
  }
  if (minutos < 60) return null;
  return bajado / minutos * 60;
}

/// Cuántas veces se conectó el cargador.
int vecesCargado(List<MuestraBateria> m) {
  var n = 0;
  for (var i = 1; i < m.length; i++) {
    if (m[i].cargando && !m[i - 1].cargando) n++;
  }
  return n;
}

double? temperaturaMaxima(List<MuestraBateria> m) => m.isEmpty ? null : m.map((x) => x.temperaturaC).reduce((a, b) => a > b ? a : b);

/// Con el consumo medido, cuántas horas dura una carga completa.
double? duracionCargaCompleta(double? porHora) => porHora == null || porHora <= 0 ? null : 100 / porHora;
