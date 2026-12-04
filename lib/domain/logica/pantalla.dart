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

// --- Precisión del toque ---

/// Dónde aparecen los objetivos, en fracción del área (x, y): 3 × 3 con margen en las orillas.
const objetivosPrecision = [
  (0.12, 0.12), (0.5, 0.12), (0.88, 0.12),
  (0.12, 0.5), (0.5, 0.5), (0.88, 0.5),
  (0.12, 0.88), (0.5, 0.88), (0.88, 0.88),
];

const nombresZona = [
  'arriba a la izquierda', 'arriba al centro', 'arriba a la derecha',
  'al centro a la izquierda', 'en el centro', 'al centro a la derecha',
  'abajo a la izquierda', 'abajo al centro', 'abajo a la derecha',
];

enum Precision { precisa, aceptable, desviada }

class ResultadoPrecision {
  const ResultadoPrecision({required this.erroresMm, required this.desvioXMm, required this.desvioYMm});

  /// Distancia en mm entre cada objetivo y el toque.
  final List<double> erroresMm;

  /// Desvío promedio con signo: si es grande, los toques caen corridos siempre hacia el mismo lado.
  final double desvioXMm, desvioYMm;

  double get promedioMm => erroresMm.reduce((a, b) => a + b) / erroresMm.length;
  int get peorZona => erroresMm.indexOf(erroresMm.reduce(max));
  double get peorMm => erroresMm[peorZona];
  bool get corrida => sqrt(desvioXMm * desvioXMm + desvioYMm * desvioYMm) >= 2;

  /// Un dedo cubre unos 8-10 mm: con 2 mm de error promedio el toque es preciso.
  Precision get veredicto => promedioMm <= 2 && peorMm <= 4
      ? Precision.precisa
      : (promedioMm <= 3.5 && peorMm <= 6 ? Precision.aceptable : Precision.desviada);
}

/// [objetivos] y [toques] en puntos de pantalla; [puntosPorMm] convierte a milímetros reales.
ResultadoPrecision evaluarPrecision(List<(double, double)> objetivos, List<(double, double)> toques, {required double puntosPorMm}) {
  assert(objetivos.length == toques.length && objetivos.isNotEmpty);
  final errores = <double>[];
  var dx = 0.0, dy = 0.0;
  for (var i = 0; i < objetivos.length; i++) {
    final x = toques[i].$1 - objetivos[i].$1, y = toques[i].$2 - objetivos[i].$2;
    errores.add(sqrt(x * x + y * y) / puntosPorMm);
    dx += x;
    dy += y;
  }
  return ResultadoPrecision(
    erroresMm: errores,
    desvioXMm: dx / objetivos.length / puntosPorMm,
    desvioYMm: dy / objetivos.length / puntosPorMm,
  );
}

/// Puntos de Flutter por milímetro real: usa los dpi físicos si el teléfono los informa bien.
double puntosPorMm({double? xdpi, required double pixelesPorPunto}) {
  const nominal = 160 / 25.4; // Android define 160 puntos por pulgada
  if (xdpi == null || xdpi < 100 || xdpi > 800 || pixelesPorPunto <= 0) return nominal;
  final real = xdpi / 25.4 / pixelesPorPunto;
  // Algunos fabricantes informan dpi incorrectos: si se aleja mucho del nominal, no se usa.
  return (real / nominal - 1).abs() > 0.35 ? nominal : real;
}

// --- Arreglos de pantalla ---

/// Colores del reparador de píxeles atascados (cambia muy rápido entre ellos).
const coloresReparador = [0xFFFF0000, 0xFF00FF00, 0xFF0000FF, 0xFFFFFFFF, 0xFF000000];

const consejosQuemado = [
  ('Usa el tema oscuro', 'En OLED, los píxeles negros están apagados y no se desgastan.'),
  ('Baja el brillo', 'El desgaste crece mucho con el brillo alto. Evita el máximo por largos ratos.'),
  ('Navegación por gestos', 'Quita la barra fija de botones de abajo, que es lo que más se marca.'),
  ('Tiempo de pantalla corto', 'Que se apague en 30 s o 1 min cuando no la usas.'),
  ('Cambia el fondo de vez en cuando', 'Y evita dejar una misma imagen fija (mapas, juegos con barras) a brillo alto por horas.'),
];

/// Calibración: lo que sí se puede ajustar en una pantalla moderna.
const calibracionPantalla = [
  ('Modo de color y balance de blancos', 'Si los blancos se ven azulados o amarillos, cambia entre "Natural", "Vivo" o la temperatura de color en Ajustes › Pantalla.'),
  ('Brillo automático', 'Android aprende de tus correcciones: si sube o baja mal, ajústalo a mano en varios lugares (de día, de noche, en interiores) durante unos días.'),
  ('Sensibilidad táctil', 'Con protector de vidrio, activa "Sensibilidad táctil" o "Modo guantes" si tu teléfono lo trae.'),
];
