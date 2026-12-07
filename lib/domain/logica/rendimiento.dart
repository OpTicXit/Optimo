/// Rendimiento medido: benchmark, prueba de calentamiento (throttling), estado térmico y núcleos.
///
/// Nada aquí "acelera" el teléfono: mide, para comparar antes y después y para saber si el calor
/// está bajando la velocidad.
library;

// --- Benchmark ---

class ResultadoBenchmark {
  const ResultadoBenchmark({
    required this.fecha,
    required this.cpuUnNucleo,
    required this.cpuMultinucleo,
    required this.memoriaGbs,
    this.escrituraMbs,
    this.aleatoriaIops,
  });
  final DateTime fecha;

  /// Puntos de procesador (más es mejor; solo sirven para comparar en el mismo teléfono o entre teléfonos con Optimo).
  final int cpuUnNucleo, cpuMultinucleo;
  final double memoriaGbs;

  /// null si no había espacio libre suficiente para medir.
  final double? escrituraMbs;
  final int? aleatoriaIops;

  Map<String, Object?> toJson() => {
        'f': fecha.millisecondsSinceEpoch,
        'c1': cpuUnNucleo,
        'cn': cpuMultinucleo,
        'm': memoriaGbs,
        'e': escrituraMbs,
        'a': aleatoriaIops,
      };

  factory ResultadoBenchmark.fromJson(Map<String, Object?> j) => ResultadoBenchmark(
        fecha: DateTime.fromMillisecondsSinceEpoch((j['f'] as num).toInt()),
        cpuUnNucleo: (j['c1'] as num).toInt(),
        cpuMultinucleo: (j['cn'] as num).toInt(),
        memoriaGbs: (j['m'] as num).toDouble(),
        escrituraMbs: (j['e'] as num?)?.toDouble(),
        aleatoriaIops: (j['a'] as num?)?.toInt(),
      );
}

/// Operaciones por milisegundo → puntos (escala cómoda de leer).
int puntosCpu(int operaciones, int ms) => ms <= 0 ? 0 : (operaciones / ms / 100).round();

/// Cambio relativo respecto de la medición anterior (0,05 = +5 %). null si no hay con qué comparar.
double? cambio(num? ahora, num? antes) => (ahora == null || antes == null || antes == 0) ? null : (ahora - antes) / antes;

/// Las mediciones varían unos puntos entre corridas: por debajo de esto no es un cambio real.
const margenRuido = 0.05;

/// "+12 %", "−8 %" o "igual" (dentro del margen de ruido).
String textoCambio(double? c) {
  if (c == null) return '';
  if (c.abs() < margenRuido) return 'igual';
  final pct = (c * 100).round();
  return pct > 0 ? '+$pct %' : '−${pct.abs()} %';
}

/// Historial: el más nuevo primero, como mucho [maximo].
List<ResultadoBenchmark> agregarAlHistorial(List<ResultadoBenchmark> h, ResultadoBenchmark r, {int maximo = 10}) =>
    [r, ...h].take(maximo).toList();

/// Qué tan rápido es el almacenamiento (escritura secuencial).
String textoAlmacenamiento(double mbs) => mbs >= 600
    ? 'Muy rápido (UFS 3 o superior)'
    : mbs >= 200
        ? 'Rápido'
        : mbs >= 80
            ? 'Normal'
            : 'Lento: con poco espacio libre o una memoria antigua, las apps tardan en abrir';

// --- Prueba de calentamiento ---

enum VeredictoCalor { mantiene, bajaAlgo, bajaMucho }

/// Rendimiento sostenido: promedio de las últimas 3 rondas contra la mejor de las 2 primeras.
double? sostenido(List<int> rondas) {
  if (rondas.length < 4) return null;
  final inicio = rondas.take(2).reduce((a, b) => a > b ? a : b);
  if (inicio <= 0) return null;
  final fin = rondas.skip(rondas.length - 3);
  return (fin.reduce((a, b) => a + b) / 3 / inicio).clamp(0, 1.2).toDouble();
}

VeredictoCalor veredictoCalor(double s) => s >= 0.85 ? VeredictoCalor.mantiene : (s >= 0.7 ? VeredictoCalor.bajaAlgo : VeredictoCalor.bajaMucho);

const textosCalor = {
  VeredictoCalor.mantiene: ('Mantiene bien el rendimiento', 'El calor casi no lo frena: puedes jugar sesiones largas sin perder fluidez.'),
  VeredictoCalor.bajaAlgo: ('Baja algo con el calor', 'Es normal en la mayoría de los teléfonos. Para sesiones largas: quita la funda y no juegues mientras carga.'),
  VeredictoCalor.bajaMucho: (
    'Baja mucho con el calor',
    'Después de unos minutos pierde bastante velocidad. Juega sin funda, sin cargar, con brillo moderado y baja los gráficos del juego un nivel: '
        'rinde más estable que al máximo.'
  ),
};

// --- Estado térmico y núcleos (lo informa Android) ---

/// Valores de PowerManager.THERMAL_STATUS_*.
enum EstadoTermico { normal, leve, moderado, severo, critico, emergencia, apagado, desconocido }

EstadoTermico estadoTermico(int? v) => v == null || v < 0 || v > 6 ? EstadoTermico.desconocido : EstadoTermico.values[v];

const textosTermico = {
  EstadoTermico.normal: ('Normal', 'Sin limitaciones por temperatura.'),
  EstadoTermico.leve: ('Tibio', 'Android empieza a cuidar la temperatura; casi no se nota.'),
  EstadoTermico.moderado: ('Caliente', 'Android ya baja un poco la velocidad para enfriarse.'),
  EstadoTermico.severo: ('Muy caliente', 'El rendimiento está limitado. Deja de jugar o cargar un rato.'),
  EstadoTermico.critico: ('Crítico', 'Limitación fuerte. Deja descansar el teléfono.'),
  EstadoTermico.emergencia: ('Emergencia', 'El sistema puede cerrar apps. Apágalo un momento.'),
  EstadoTermico.apagado: ('Apagándose', 'Se apagará para protegerse.'),
  EstadoTermico.desconocido: ('Sin dato', 'Tu versión de Android no informa el estado térmico.'),
};

class Nucleo {
  const Nucleo({this.actualMhz, this.maxMhz});
  final int? actualMhz, maxMhz;

  /// Fracción de la frecuencia máxima (null si el núcleo está apagado o no se puede leer).
  double? get uso => actualMhz == null || maxMhz == null || maxMhz == 0 ? null : (actualMhz! / maxMhz!).clamp(0, 1).toDouble();
}

class EstadoRendimiento {
  const EstadoRendimiento({
    required this.termico,
    this.presionTermica,
    this.nucleos = const [],
    this.temperaturaBateria,
    this.encendidoDesde,
  });
  final EstadoTermico termico;

  /// Presión por calor que informa Android 11+: 0 = fresco, 1 = empieza a limitar la velocidad.
  final double? presionTermica;
  final List<Nucleo> nucleos;
  final double? temperaturaBateria;

  /// Tiempo desde el último reinicio.
  final Duration? encendidoDesde;
}

/// Reiniciar de vez en cuando cierra procesos que se quedaron trabados y libera memoria de verdad.
bool convieneReiniciar(Duration? encendido) => encendido != null && encendido.inDays >= 7;

/// "3 días", "5 h", "20 min".
String fmtEncendido(Duration d) => d.inDays >= 1 ? '${d.inDays} ${d.inDays == 1 ? 'día' : 'días'}' : (d.inHours >= 1 ? '${d.inHours} h' : '${d.inMinutes} min');

// --- Compilar juegos al máximo ---

/// Modo de compilación de ART: "speed" compila todo (más rápido, ocupa más); "speed-profile" es lo normal.
String modoCompilacion({required bool maximo}) => maximo ? 'speed' : 'speed-profile';
