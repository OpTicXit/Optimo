import 'logica/juego.dart';
import 'logica/rendimiento.dart';

enum ModoTema { sistema, claro, oscuro }

/// Acento neón (mismo orden que AcentoNeon en core/tema.dart).
enum Acento { verde, azul, rosa, morado }

/// Preferencias de Optimo (se guardan solo en el teléfono).
class Ajustes {
  const Ajustes({
    this.umbralGrandesMb = 100,
    this.mesesVideos = 6,
    this.sensibilidad = 6,
    this.tema = ModoTema.oscuro,
    this.acento = Acento.verde,
    this.modoGuiado = false,
    this.introVista = false,
    this.ultimaVersionVista,
    this.originalesSistema,
    this.perfilActivo,
    this.modosJuego = const {},
    this.benchmarks = const [],
    this.compilados = const {},
    this.sesionJuego,
    this.resolucionJuego = 1.0,
    this.noMolestarJuego = true,
    this.historialBateria = false,
  });

  /// Tamaño mínimo para "archivos grandes".
  final int umbralGrandesMb;

  /// Antigüedad mínima para "videos antiguos".
  final int mesesVideos;

  /// Bits de diferencia de dHash para considerar dos fotos parecidas.
  final int sensibilidad;
  final ModoTema tema;
  final Acento acento;

  /// Asistente paso a paso y consejos en cada pantalla, para quien no conoce estas herramientas.
  final bool modoGuiado;
  final bool introVista;

  /// "nombre+compilación" de la última versión cuyas novedades vio el usuario.
  final String? ultimaVersionVista;

  /// Valores del sistema antes del primer perfil (para restaurarlos). null = nunca se cambió nada.
  final Map<String, String?>? originalesSistema;
  final String? perfilActivo;

  /// Modo de juego elegido por paquete.
  final Map<String, String> modosJuego;

  /// Resultados del benchmark, el más nuevo primero.
  final List<ResultadoBenchmark> benchmarks;

  /// Juegos compilados al máximo con Optimo (para poder volverlos a lo normal).
  final Set<String> compilados;

  /// Partida en curso: lo que hay que restaurar al terminar. null = no hay ninguna.
  final SesionJuego? sesionJuego;

  /// Fracción de la resolución para jugar (1 = completa). Ver factoresResolucion.
  final double resolucionJuego;
  final bool noMolestarJuego;

  /// Registro de batería cada 15 minutos (lo activa el usuario).
  final bool historialBateria;

  static const opcionesMb = [10, 25, 50, 100, 250, 500, 1000];
  static const opcionesMeses = [3, 6, 12, 24];

  Ajustes copyWith({
    int? umbralGrandesMb,
    int? mesesVideos,
    int? sensibilidad,
    ModoTema? tema,
    Acento? acento,
    bool? modoGuiado,
    bool? introVista,
    String? ultimaVersionVista,
    Map<String, String?>? originalesSistema,
    bool borrarOriginales = false,
    String? perfilActivo,
    bool borrarPerfil = false,
    Map<String, String>? modosJuego,
    List<ResultadoBenchmark>? benchmarks,
    Set<String>? compilados,
    SesionJuego? sesionJuego,
    bool borrarSesion = false,
    double? resolucionJuego,
    bool? noMolestarJuego,
    bool? historialBateria,
  }) =>
      Ajustes(
        umbralGrandesMb: umbralGrandesMb ?? this.umbralGrandesMb,
        mesesVideos: mesesVideos ?? this.mesesVideos,
        sensibilidad: sensibilidad ?? this.sensibilidad,
        tema: tema ?? this.tema,
        acento: acento ?? this.acento,
        modoGuiado: modoGuiado ?? this.modoGuiado,
        introVista: introVista ?? this.introVista,
        ultimaVersionVista: ultimaVersionVista ?? this.ultimaVersionVista,
        originalesSistema: borrarOriginales ? null : (originalesSistema ?? this.originalesSistema),
        perfilActivo: borrarPerfil ? null : (perfilActivo ?? this.perfilActivo),
        modosJuego: modosJuego ?? this.modosJuego,
        benchmarks: benchmarks ?? this.benchmarks,
        compilados: compilados ?? this.compilados,
        sesionJuego: borrarSesion ? null : (sesionJuego ?? this.sesionJuego),
        resolucionJuego: resolucionJuego ?? this.resolucionJuego,
        noMolestarJuego: noMolestarJuego ?? this.noMolestarJuego,
        historialBateria: historialBateria ?? this.historialBateria,
      );

  Map<String, Object?> toJson() => {
        'mb': umbralGrandesMb,
        'meses': mesesVideos,
        'sens': sensibilidad,
        'tema': tema.name,
        'acento': acento.name,
        'guiado': modoGuiado,
        'intro': introVista,
        'version': ultimaVersionVista,
        'originales': originalesSistema,
        'perfil': perfilActivo,
        'juegos': modosJuego,
        'bench': [for (final b in benchmarks) b.toJson()],
        'compilados': compilados.toList(),
        'sesion': sesionJuego?.toJson(),
        'resJuego': resolucionJuego,
        'dndJuego': noMolestarJuego,
        'histBat': historialBateria,
      };

  factory Ajustes.fromJson(Map<String, Object?> j) => Ajustes(
        umbralGrandesMb: (j['mb'] as num?)?.toInt() ?? 100,
        mesesVideos: (j['meses'] as num?)?.toInt() ?? 6,
        sensibilidad: (j['sens'] as num?)?.toInt() ?? 6,
        tema: ModoTema.values.asNameMap()[j['tema']] ?? ModoTema.oscuro,
        acento: Acento.values.asNameMap()[j['acento']] ?? Acento.verde,
        modoGuiado: j['guiado'] as bool? ?? false,
        introVista: j['intro'] as bool? ?? false,
        ultimaVersionVista: j['version'] as String?,
        originalesSistema: (j['originales'] as Map?)?.map((k, v) => MapEntry(k as String, v as String?)),
        perfilActivo: j['perfil'] as String?,
        modosJuego: ((j['juegos'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String)),
        benchmarks: [
          for (final b in (j['bench'] as List?) ?? const [])
            ResultadoBenchmark.fromJson((b as Map).map((k, v) => MapEntry(k as String, v))),
        ],
        compilados: {for (final c in (j['compilados'] as List?) ?? const []) c as String},
        sesionJuego: j['sesion'] is Map
            ? SesionJuego.fromJson((j['sesion']! as Map).map((k, v) => MapEntry(k as String, v)))
            : null,
        resolucionJuego: (j['resJuego'] as num?)?.toDouble() ?? 1.0,
        noMolestarJuego: j['dndJuego'] as bool? ?? true,
        historialBateria: j['histBat'] as bool? ?? false,
      );
}

abstract class RepositorioAjustes {
  Ajustes leer();
  Future<void> guardar(Ajustes a);
}

class AjustesEnMemoria implements RepositorioAjustes {
  AjustesEnMemoria([this._a = const Ajustes()]);
  Ajustes _a;
  @override
  Ajustes leer() => _a;
  @override
  Future<void> guardar(Ajustes a) async => _a = a;
}
