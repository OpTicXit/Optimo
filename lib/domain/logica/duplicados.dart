import '../entidades.dart';
import 'dhash.dart';

/// Un grupo de fotos duplicadas (exactas) o parecidas.
class GrupoDuplicados {
  GrupoDuplicados({required this.archivos, required this.exacto, required this.conservar});

  /// Ordenados: primero el que se sugiere conservar.
  final List<ArchivoMedio> archivos;
  final bool exacto;

  /// El archivo que se sugiere conservar.
  final ArchivoMedio conservar;

  /// Espacio que se libera si se borran todos menos el sugerido.
  int get bytesRecuperables =>
      archivos.where((a) => a != conservar).fold(0, (s, a) => s + a.tamano);
}

class ResultadoDuplicados {
  const ResultadoDuplicados({required this.exactos, required this.parecidas, required this.analizadas});
  final List<GrupoDuplicados> exactos;
  final List<GrupoDuplicados> parecidas;
  final int analizadas;

  int get bytesRecuperablesExactos => exactos.fold(0, (s, g) => s + g.bytesRecuperables);
}

/// En duplicados exactos se conserva el más antiguo (normalmente el original).
ArchivoMedio _masAntiguo(List<ArchivoMedio> l) => l.reduce((a, b) {
      final c = a.fecha.compareTo(b.fecha);
      if (c != 0) return c <= 0 ? a : b;
      return a.nombre.compareTo(b.nombre) <= 0 ? a : b;
    });

/// En fotos parecidas se sugiere conservar la de mayor resolución (y luego la más pesada).
ArchivoMedio _mejorCalidad(List<ArchivoMedio> l) => l.reduce((a, b) {
      if (a.pixeles != b.pixeles) return a.pixeles >= b.pixeles ? a : b;
      if (a.tamano != b.tamano) return a.tamano >= b.tamano ? a : b;
      return a.fecha.compareTo(b.fecha) >= 0 ? a : b;
    });

List<ArchivoMedio> _ordenar(List<ArchivoMedio> l, ArchivoMedio primero) =>
    [primero, ...l.where((a) => a != primero).toList()..sort((a, b) => b.tamano.compareTo(a.tamano))];

/// Agrupa por huella de contenido (mismo tamaño y mismo SHA-256 = mismo archivo).
List<GrupoDuplicados> agruparExactos(Map<ArchivoMedio, String> huellas) {
  final grupos = <String, List<ArchivoMedio>>{};
  huellas.forEach((a, h) => grupos.putIfAbsent('${a.tamano}:$h', () => []).add(a));
  final out = <GrupoDuplicados>[];
  for (final l in grupos.values) {
    if (l.length < 2) continue;
    final c = _masAntiguo(l);
    out.add(GrupoDuplicados(archivos: _ordenar(l, c), exacto: true, conservar: c));
  }
  out.sort((a, b) => b.bytesRecuperables.compareTo(a.bytesRecuperables));
  return out;
}

/// Árbol BK: busca rápido los hashes a distancia de Hamming <= umbral.
class _ArbolBK {
  _Nodo? _raiz;

  void agregar(Huella64 h, int indice) {
    final nuevo = _Nodo(h, indice);
    if (_raiz == null) {
      _raiz = nuevo;
      return;
    }
    var n = _raiz!;
    while (true) {
      final d = n.h.distancia(h);
      final hijo = n.hijos[d];
      if (hijo == null) {
        n.hijos[d] = nuevo;
        return;
      }
      n = hijo;
    }
  }

  List<int> buscar(Huella64 h, int umbral) {
    final out = <int>[];
    final pila = <_Nodo>[?_raiz];
    while (pila.isNotEmpty) {
      final n = pila.removeLast();
      final d = n.h.distancia(h);
      if (d <= umbral) out.add(n.indice);
      for (final e in n.hijos.entries) {
        if (e.key >= d - umbral && e.key <= d + umbral) pila.add(e.value);
      }
    }
    return out;
  }
}

class _Nodo {
  _Nodo(this.h, this.indice);
  final Huella64 h;
  final int indice;
  final hijos = <int, _Nodo>{};
}

/// Agrupa fotos cuyo dHash difiere en `umbral` bits o menos (unión transitiva).
List<GrupoDuplicados> agruparParecidas(Map<ArchivoMedio, Huella64> hashes, {int umbral = 6}) {
  final items = hashes.entries.toList();
  final padre = List<int>.generate(items.length, (i) => i);
  int raiz(int i) {
    while (padre[i] != i) {
      padre[i] = padre[padre[i]];
      i = padre[i];
    }
    return i;
  }

  final arbol = _ArbolBK();
  for (var i = 0; i < items.length; i++) {
    for (final j in arbol.buscar(items[i].value, umbral)) {
      final a = raiz(i), b = raiz(j);
      if (a != b) padre[a] = b;
    }
    arbol.agregar(items[i].value, i);
  }
  final grupos = <int, List<ArchivoMedio>>{};
  for (var i = 0; i < items.length; i++) {
    grupos.putIfAbsent(raiz(i), () => []).add(items[i].key);
  }
  final out = <GrupoDuplicados>[];
  for (final l in grupos.values) {
    if (l.length < 2) continue;
    final c = _mejorCalidad(l);
    out.add(GrupoDuplicados(archivos: _ordenar(l, c), exacto: false, conservar: c));
  }
  out.sort((a, b) => b.archivos.length.compareTo(a.archivos.length));
  return out;
}
