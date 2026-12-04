/// Pruebas de pantalla: cobertura de la prueba táctil, frecuencia medida y tamaño.
library;

import 'dart:math';

/// Cuadrícula de la prueba táctil: el usuario pasa el dedo por toda la pantalla y las celdas
/// que nunca se marcan señalan una zona que no responde.
class CuadriculaTactil {
  CuadriculaTactil(this.columnas, this.filas);

  /// Celdas de unos [lado] puntos según el tamaño de la pantalla.
  factory CuadriculaTactil.para(double ancho, double alto, {double lado = 48}) =>
      CuadriculaTactil((ancho / lado).floor().clamp(4, 16), (alto / lado).floor().clamp(6, 30));

  final int columnas;
  final int filas;
  final Set<int> tocadas = {};

  int get total => columnas * filas;
  double get cobertura => tocadas.length / total;
  bool get completa => tocadas.length == total;

  /// Índice de la celda en (x, y) dentro de un área de [ancho] × [alto], o null si está fuera.
  int? celda(double x, double y, double ancho, double alto) {
    if (x < 0 || y < 0 || x >= ancho || y >= alto || ancho <= 0 || alto <= 0) return null;
    final c = (x / ancho * columnas).floor().clamp(0, columnas - 1);
    final f = (y / alto * filas).floor().clamp(0, filas - 1);
    return f * columnas + c;
  }

  /// Marca la celda del punto. true si es nueva.
  bool marcar(double x, double y, double ancho, double alto) {
    final i = celda(x, y, ancho, alto);
    return i != null && tocadas.add(i);
  }

  /// Marca también las celdas entre dos puntos seguidos (un deslizamiento rápido salta celdas).
  void marcarTrazo(double x0, double y0, double x1, double y1, double ancho, double alto) {
    final paso = min(ancho / columnas, alto / filas) / 2;
    final distancia = sqrt(pow(x1 - x0, 2) + pow(y1 - y0, 2));
    final n = max(1, (distancia / paso).ceil());
    for (var k = 0; k <= n; k++) {
      marcar(x0 + (x1 - x0) * k / n, y0 + (y1 - y0) * k / n, ancho, alto);
    }
  }

  List<int> get faltantes => [for (var i = 0; i < total; i++) if (!tocadas.contains(i)) i];

  void reiniciar() => tocadas.clear();
}

/// Frecuencia real a partir de los intervalos entre cuadros (mediana, para ignorar saltos).
double? hzMedidos(List<Duration> intervalos) {
  final validos = [for (final d in intervalos) if (d.inMicroseconds > 2000 && d.inMicroseconds < 100000) d.inMicroseconds]..sort();
  if (validos.length < 10) return null;
  final mediana = validos[validos.length ~/ 2];
  return 1e6 / mediana;
}

/// Redondea a la frecuencia comercial más cercana si está a menos de 3 Hz (59,9 → 60).
double hzRedondeados(double hz) {
  const comunes = [30.0, 48.0, 50.0, 60.0, 72.0, 90.0, 96.0, 120.0, 144.0, 165.0];
  for (final c in comunes) {
    if ((hz - c).abs() < 3) return c;
  }
  return hz.roundToDouble();
}

/// Diagonal en pulgadas a partir de los píxeles y la densidad física.
double? pulgadas(int anchoPx, int altoPx, double xdpi, double ydpi) {
  if (anchoPx <= 0 || altoPx <= 0 || xdpi <= 0 || ydpi <= 0) return null;
  return sqrt(pow(anchoPx / xdpi, 2) + pow(altoPx / ydpi, 2));
}

/// Colores de la prueba de píxeles (nombre, ARGB).
const coloresPrueba = [
  ('Negro', 0xFF000000, 'Busca puntos de luz: son píxeles atascados encendidos.'),
  ('Blanco', 0xFFFFFFFF, 'Busca puntos oscuros (píxeles muertos) y manchas amarillas o sombras.'),
  ('Rojo', 0xFFFF0000, 'Un punto negro o de otro color es un subpíxel dañado.'),
  ('Verde', 0xFF00FF00, 'Un punto negro o de otro color es un subpíxel dañado.'),
  ('Azul', 0xFF0000FF, 'Un punto negro o de otro color es un subpíxel dañado.'),
  ('Gris', 0xFF808080, 'Busca siluetas fijas (barra de estado, teclado): es pantalla "quemada", común en OLED.'),
];

/// Qué revisar si el toque falla, del arreglo más simple al más serio.
const arreglosToque = [
  ('Limpia la pantalla y sécate las manos', 'La grasa, el agua o el sudor confunden al sensor y causan toques que no hiciste.'),
  ('Revisa el protector de pantalla', 'Un vidrio grueso, despegado o con burbujas reduce la sensibilidad. Si tu teléfono tiene "Sensibilidad táctil" o "Modo guantes", actívalo en Ajustes › Pantalla.'),
  ('Desconecta el cargador', 'Un cargador genérico o dañado puede causar toques fantasma mientras carga. Si sin cargador el problema desaparece, cambia el cargador.'),
  ('Quita la funda', 'Algunas fundas metálicas o magnéticas, o muy ajustadas en los bordes, provocan toques en las orillas.'),
  ('Reinicia el teléfono', 'Si el toque se trabó por un error del sistema, un reinicio lo resuelve.'),
  ('Haz la prueba táctil', 'Si una misma zona nunca se marca, es un fallo del panel táctil (hardware): necesita servicio técnico. Ninguna app puede recalibrarlo.'),
];

/// Datos de la pantalla leídos de Android.
class InfoPantalla {
  const InfoPantalla({
    required this.anchoPx,
    required this.altoPx,
    required this.xdpi,
    required this.ydpi,
    required this.densidadDpi,
    required this.refrescoHz,
    required this.frecuencias,
    this.hdr = const [],
    this.colorAmplio = false,
    this.brillo,
    this.brilloAuto,
  });
  final int anchoPx, altoPx;
  final double xdpi, ydpi;
  final int densidadDpi;
  final double refrescoHz;
  final List<double> frecuencias;
  final List<String> hdr;
  final bool colorAmplio;

  /// 0-255 en la mayoría de teléfonos (algunos usan otra escala).
  final int? brillo;
  final bool? brilloAuto;

  double? get diagonal => pulgadas(anchoPx, altoPx, xdpi, ydpi);
  double get refrescoMaxHz => frecuencias.isEmpty ? refrescoHz : frecuencias.reduce(max);
}
