/// Novedades de cada versión (assets/novedades.json) y cuándo mostrarlas.
library;

class Novedad {
  const Novedad({required this.version, required this.fecha, required this.cambios});
  final String version; // "1.1.0"
  final String fecha; // "2026-12-02"
  final List<String> cambios;

  factory Novedad.fromJson(Map<String, Object?> j) => Novedad(
        version: j['version']! as String,
        fecha: j['fecha'] as String? ?? '',
        cambios: [for (final c in j['cambios']! as List<Object?>) c! as String],
      );
}

/// Compara versiones "a.b.c". Negativo si a < b.
int compararVersiones(String a, String b) {
  List<int> partes(String v) => [for (final p in v.split('+').first.split('.')) int.tryParse(p) ?? 0];
  final x = partes(a), y = partes(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

/// Qué novedades mostrar al abrir la app.
///
/// - Primera instalación (`ultimaVista` null): nada, se guarda la versión actual.
/// - Misma versión y compilación: nada.
/// - Versión nueva: todas las entradas posteriores a la última vista, hasta la actual.
/// - Misma versión con otra compilación (APK de prueba): la entrada de la versión actual.
List<Novedad> novedadesParaMostrar(List<Novedad> todas, {required String? ultimaVista, required String actual}) {
  if (ultimaVista == null || ultimaVista == actual) return const [];
  final vista = ultimaVista.split('+').first;
  final hoy = actual.split('+').first;
  final nuevas = [
    for (final n in todas)
      if (compararVersiones(n.version, vista) > 0 && compararVersiones(n.version, hoy) <= 0) n,
  ];
  if (nuevas.isNotEmpty) {
    return nuevas..sort((a, b) => compararVersiones(b.version, a.version));
  }
  return [for (final n in todas) if (compararVersiones(n.version, hoy) == 0) n];
}
