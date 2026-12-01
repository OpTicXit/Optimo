import '../entidades.dart';
import '../servicios.dart';
import 'dhash.dart';
import 'duplicados.dart';

enum FaseAnalisis { exactos, parecidas, listo }

class ProgresoAnalisis {
  const ProgresoAnalisis(this.fase, this.hechos, this.total);
  final FaseAnalisis fase;
  final int hechos;
  final int total;
  double get fraccion => total == 0 ? 1 : hechos / total;
}

/// Busca fotos duplicadas exactas y parecidas.
///
/// 1. Exactas: solo se calcula la huella SHA-256 de las fotos que comparten tamaño.
/// 2. Parecidas: dHash de cada foto (las copias exactas cuentan una sola vez).
///
/// Se ejecuta dentro de un isolate (ver data/analisis_isolate.dart) para no
/// congelar la interfaz; aquí no hay nada de Flutter, así que se prueba directo.
Future<ResultadoDuplicados> analizarDuplicados(
  List<ArchivoMedio> imagenes,
  FuenteAnalisis fuente, {
  int umbral = 6,
  void Function(ProgresoAnalisis)? progreso,
  bool Function()? cancelado,
}) async {
  // --- fase 1: duplicados exactos ---
  final porTamano = <int, List<ArchivoMedio>>{};
  for (final a in imagenes) {
    if (a.tamano > 0) porTamano.putIfAbsent(a.tamano, () => []).add(a);
  }
  final candidatos = [for (final l in porTamano.values) if (l.length > 1) ...l];
  final huellas = <ArchivoMedio, String>{};
  for (var i = 0; i < candidatos.length; i++) {
    if (cancelado?.call() ?? false) break;
    final h = await fuente.huella(candidatos[i].uri);
    if (h != null) huellas[candidatos[i]] = h;
    progreso?.call(ProgresoAnalisis(FaseAnalisis.exactos, i + 1, candidatos.length));
  }
  final exactos = agruparExactos(huellas);

  // --- fase 2: parecidas (una sola representante por grupo exacto) ---
  final copias = {for (final g in exactos) ...g.archivos.where((a) => a != g.conservar)};
  final representantes = [for (final a in imagenes) if (!copias.contains(a)) a];
  final hashes = <ArchivoMedio, Huella64>{};
  for (var i = 0; i < representantes.length; i++) {
    if (cancelado?.call() ?? false) break;
    final g = await fuente.grises(representantes[i].uri, anchoDHash, altoDHash);
    if (g != null && g.length == anchoDHash * altoDHash) hashes[representantes[i]] = dHash(g);
    progreso?.call(ProgresoAnalisis(FaseAnalisis.parecidas, i + 1, representantes.length));
  }
  final parecidas = agruparParecidas(hashes, umbral: umbral);
  progreso?.call(ProgresoAnalisis(FaseAnalisis.listo, imagenes.length, imagenes.length));
  return ResultadoDuplicados(exactos: exactos, parecidas: parecidas, analizadas: imagenes.length);
}
