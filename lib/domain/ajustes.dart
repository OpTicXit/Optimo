enum ModoTema { sistema, claro, oscuro }

/// Preferencias de Optimo (se guardan solo en el teléfono).
class Ajustes {
  const Ajustes({
    this.umbralGrandesMb = 100,
    this.mesesVideos = 6,
    this.sensibilidad = 6,
    this.tema = ModoTema.sistema,
    this.introVista = false,
    this.ultimaVersionVista,
  });

  /// Tamaño mínimo para "archivos grandes".
  final int umbralGrandesMb;

  /// Antigüedad mínima para "videos antiguos".
  final int mesesVideos;

  /// Bits de diferencia de dHash para considerar dos fotos parecidas.
  final int sensibilidad;
  final ModoTema tema;
  final bool introVista;

  /// "nombre+compilación" de la última versión cuyas novedades vio el usuario.
  final String? ultimaVersionVista;

  static const opcionesMb = [10, 25, 50, 100, 250, 500, 1000];
  static const opcionesMeses = [3, 6, 12, 24];

  Ajustes copyWith({
    int? umbralGrandesMb,
    int? mesesVideos,
    int? sensibilidad,
    ModoTema? tema,
    bool? introVista,
    String? ultimaVersionVista,
  }) =>
      Ajustes(
        umbralGrandesMb: umbralGrandesMb ?? this.umbralGrandesMb,
        mesesVideos: mesesVideos ?? this.mesesVideos,
        sensibilidad: sensibilidad ?? this.sensibilidad,
        tema: tema ?? this.tema,
        introVista: introVista ?? this.introVista,
        ultimaVersionVista: ultimaVersionVista ?? this.ultimaVersionVista,
      );

  Map<String, Object?> toJson() => {
        'mb': umbralGrandesMb,
        'meses': mesesVideos,
        'sens': sensibilidad,
        'tema': tema.name,
        'intro': introVista,
        'version': ultimaVersionVista,
      };

  factory Ajustes.fromJson(Map<String, Object?> j) => Ajustes(
        umbralGrandesMb: (j['mb'] as num?)?.toInt() ?? 100,
        mesesVideos: (j['meses'] as num?)?.toInt() ?? 6,
        sensibilidad: (j['sens'] as num?)?.toInt() ?? 6,
        tema: ModoTema.values.asNameMap()[j['tema']] ?? ModoTema.sistema,
        introVista: j['intro'] as bool? ?? false,
        ultimaVersionVista: j['version'] as String?,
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
