/// Lanzador de juegos: prepara el teléfono antes de jugar y lo deja como estaba al terminar.
library;

import 'perfiles.dart';

// --- Resolución (wm size / wm density, con Shizuku) ---

class ResolucionPantalla {
  const ResolucionPantalla({
    required this.ancho,
    required this.alto,
    required this.densidad,
    this.anchoActual,
    this.altoActual,
    this.densidadActual,
  });

  /// Resolución y densidad físicas de la pantalla.
  final int ancho, alto, densidad;

  /// Valores cambiados por el usuario o por otra app (null = los físicos).
  final int? anchoActual, altoActual, densidadActual;

  /// Lo que hay que mandar a `wm size` para volver a como estaba: "reset" o "AxB".
  String get tamanoParaRestaurar => anchoActual == null || altoActual == null ? 'reset' : '${anchoActual}x$altoActual';
  String get densidadParaRestaurar => densidadActual == null ? 'reset' : '$densidadActual';
}

final _tamano = RegExp(r'(Physical|Override) size:\s*(\d+)x(\d+)');
final _densidad = RegExp(r'(Physical|Override) density:\s*(\d+)');

/// Interpreta la salida de `wm size` y `wm density`. null si no se entiende.
ResolucionPantalla? leerResolucionWm(String salidaTamano, String salidaDensidad) {
  int? ancho, alto, densidad, anchoO, altoO, densidadO;
  for (final m in _tamano.allMatches(salidaTamano)) {
    if (m.group(1) == 'Physical') {
      ancho = int.parse(m.group(2)!);
      alto = int.parse(m.group(3)!);
    } else {
      anchoO = int.parse(m.group(2)!);
      altoO = int.parse(m.group(3)!);
    }
  }
  for (final m in _densidad.allMatches(salidaDensidad)) {
    if (m.group(1) == 'Physical') {
      densidad = int.parse(m.group(2)!);
    } else {
      densidadO = int.parse(m.group(2)!);
    }
  }
  if (ancho == null || alto == null || densidad == null) return null;
  return ResolucionPantalla(
      ancho: ancho, alto: alto, densidad: densidad, anchoActual: anchoO, altoActual: altoO, densidadActual: densidadO);
}

/// Opciones de resolución para jugar (fracción del lado de la pantalla).
const factoresResolucion = [1.0, 0.85, 0.75, 0.67];

const _nombresResolucion = ['Completa', 'Alta', 'Media', 'Baja'];

String nombreResolucion(double factor) {
  final i = factoresResolucion.indexOf(factor);
  return i < 0 ? '${(factor * 100).round()} %' : _nombresResolucion[i];
}

int _par(double v) => (v / 2).round() * 2;

/// Tamaño y densidad reducidos en la misma proporción: todo se ve del mismo tamaño, con menos píxeles.
(int, int, int) resolucionReducida(ResolucionPantalla r, double factor) {
  final base = r.densidadActual ?? r.densidad;
  return (_par(r.ancho * factor), _par(r.alto * factor), (base * factor).round());
}

/// Cuántos píxeles menos dibuja la GPU (0,44 = 44 % menos).
double ahorroPixeles(double factor) => 1 - factor * factor;

// --- No molestar (cmd notification set_dnd) ---

/// Valor de Settings.Global.zen_mode → modo para restaurar con `cmd notification set_dnd`.
String modoNoMolestar(String? zenMode) => switch (zenMode) {
      '1' => 'priority',
      '2' => 'none',
      '3' => 'alarms',
      _ => 'off',
    };

// --- Sesión de juego ---

class SesionJuego {
  const SesionJuego({
    required this.paquete,
    required this.nombre,
    required this.inicio,
    this.ajustesAntes = const {},
    this.modoJuegoAntes,
    this.noMolestarAntes,
    this.tamanoAntes,
    this.densidadAntes,
  });
  final String paquete, nombre;
  final DateTime inicio;

  /// Ajustes del sistema que se cambiaron, con su valor anterior.
  final Map<String, String?> ajustesAntes;
  final String? modoJuegoAntes;

  /// Modo de No molestar para restaurar (null = no se tocó).
  final String? noMolestarAntes;

  /// Para `wm size` / `wm density` al terminar (null = no se cambió la resolución).
  final String? tamanoAntes, densidadAntes;

  SesionJuego con({
    Map<String, String?>? ajustesAntes,
    String? modoJuegoAntes,
    String? noMolestarAntes,
    String? tamanoAntes,
    String? densidadAntes,
  }) =>
      SesionJuego(
        paquete: paquete,
        nombre: nombre,
        inicio: inicio,
        ajustesAntes: ajustesAntes ?? this.ajustesAntes,
        modoJuegoAntes: modoJuegoAntes ?? this.modoJuegoAntes,
        noMolestarAntes: noMolestarAntes ?? this.noMolestarAntes,
        tamanoAntes: tamanoAntes ?? this.tamanoAntes,
        densidadAntes: densidadAntes ?? this.densidadAntes,
      );

  Map<String, Object?> toJson() => {
        'p': paquete,
        'n': nombre,
        'i': inicio.millisecondsSinceEpoch,
        'a': ajustesAntes,
        'mj': modoJuegoAntes,
        'nm': noMolestarAntes,
        'ta': tamanoAntes,
        'da': densidadAntes,
      };

  factory SesionJuego.fromJson(Map<String, Object?> j) => SesionJuego(
        paquete: j['p']! as String,
        nombre: j['n']! as String,
        inicio: DateTime.fromMillisecondsSinceEpoch((j['i']! as num).toInt()),
        ajustesAntes: ((j['a'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String?)),
        modoJuegoAntes: j['mj'] as String?,
        noMolestarAntes: j['nm'] as String?,
        tamanoAntes: j['ta'] as String?,
        densidadAntes: j['da'] as String?,
      );
}

/// Ajustes del sistema para jugar: frecuencia máxima fija y sin ahorro de batería.
List<CambioAjuste> cambiosParaJugar({required double refrescoMaxHz}) {
  final hz = refrescoMaxHz == refrescoMaxHz.roundToDouble() ? '${refrescoMaxHz.toInt()}' : refrescoMaxHz.toStringAsFixed(1);
  return [
    if (refrescoMaxHz > 61) CambioAjuste(ClaveSistema.refrescoMax, hz),
    if (refrescoMaxHz > 61) CambioAjuste(ClaveSistema.refrescoMin, hz),
    const CambioAjuste(ClaveSistema.ahorro, '0'),
  ];
}
