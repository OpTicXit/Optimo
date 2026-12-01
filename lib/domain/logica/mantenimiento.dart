import '../entidades.dart';

/// Acciones que el mantenimiento completo puede aplicar por su cuenta (todas reversibles o inocuas).
enum PasoMantenimiento { borrarCaches, animaciones, optimizarApps, cerrarSegundoPlano }

class PasoPlan {
  const PasoPlan({
    required this.paso,
    required this.titulo,
    required this.detalle,
    required this.recomendado,
    required this.disponible,
    this.motivoNoDisponible,
  });
  final PasoMantenimiento paso;
  final String titulo;
  final String detalle;

  /// Se marca por defecto.
  final bool recomendado;

  /// Se puede aplicar ahora (p. ej. Shizuku listo).
  final bool disponible;
  final String? motivoNoDisponible;
}

/// Estado medible del teléfono antes y después del mantenimiento.
class Fotografia {
  const Fotografia({required this.libre, required this.cache, required this.ramDisponible, required this.puntuacion});
  final int libre;
  final int cache;
  final int ramDisponible;
  final int puntuacion;
}

const _mb = 1024 * 1024;

/// Arma el plan según lo analizado. Lo que no es seguro o no tiene efecto medible no se marca.
List<PasoPlan> planMantenimiento({
  required int cacheTotal,
  required double escalaAnimacion,
  required bool puedeEscribirAjustes,
  required EstadoShizuku shizuku,
  required Bateria? bateria,
}) {
  final listo = shizuku.permitido;
  const sinShizuku = 'Requiere Shizuku activo y con permiso para Optimo.';
  final bateriaOk = bateria == null || bateria.cargando || bateria.nivel >= 30;
  return [
    PasoPlan(
      paso: PasoMantenimiento.borrarCaches,
      titulo: 'Borrar la caché de todas las apps',
      detalle: 'Libera espacio de inmediato. Las apps conservan tus datos y sesiones; la caché se vuelve a crear con el uso.',
      recomendado: listo && cacheTotal >= 100 * _mb,
      disponible: listo,
      motivoNoDisponible: listo ? null : sinShizuku,
    ),
    PasoPlan(
      paso: PasoMantenimiento.animaciones,
      titulo: 'Animaciones a 0,5x',
      detalle: 'Cada transición dura la mitad, así que abrir apps y cambiar de pantalla se siente más ágil. '
          'Se puede volver a 1x desde la Revisión o el modo avanzado.',
      recomendado: (listo || puedeEscribirAjustes) && escalaAnimacion > 0.5,
      disponible: listo || puedeEscribirAjustes,
      motivoNoDisponible: (listo || puedeEscribirAjustes) ? null : 'Requiere Shizuku o el modo avanzado por ADB.',
    ),
    PasoPlan(
      paso: PasoMantenimiento.optimizarApps,
      titulo: 'Optimizar las apps (compilación ART)',
      detalle: 'Hace ahora lo que Android hace de noche mientras carga: compila las apps para que abran más rápido, '
          'sobre todo las recién instaladas o actualizadas. Puede tardar varios minutos y calentar un poco el teléfono.',
      recomendado: listo && bateriaOk,
      disponible: listo,
      motivoNoDisponible: listo ? null : sinShizuku,
    ),
    PasoPlan(
      paso: PasoMantenimiento.cerrarSegundoPlano,
      titulo: 'Cerrar apps en segundo plano',
      detalle: 'Libera RAM por un momento. Android vuelve a abrir las apps cuando las necesita, así que no hace el '
          'teléfono más rápido y puede gastar algo más de batería. Úsalo si una app se quedó trabada.',
      recomendado: false,
      disponible: listo,
      motivoNoDisponible: listo ? null : sinShizuku,
    ),
  ];
}

/// Cambios medidos entre antes y después (positivo = mejora).
class Informe {
  const Informe(this.antes, this.despues);
  final Fotografia antes;
  final Fotografia despues;

  int get espacioLiberado => (despues.libre - antes.libre).clamp(0, 1 << 62);
  int get cacheLiberada => (antes.cache - despues.cache).clamp(0, 1 << 62);
  int get ramLiberada => (despues.ramDisponible - antes.ramDisponible).clamp(0, 1 << 62);
  int get cambioPuntuacion => despues.puntuacion - antes.puntuacion;
}
