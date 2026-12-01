import '../entidades.dart';

enum Gravedad { bien, sugerencia, importante }

/// Qué puede hacer el usuario con un hallazgo.
enum AccionRevision {
  ninguna,
  limpiar,
  animaciones, // aplicar 0,5x (modo ADB) o abrir Opciones de desarrollador
  ahorroBateria,
  fondo,
  actualizar,
  verApps,
  verCaches,
  accesoUso,
}

class Hallazgo {
  const Hallazgo({
    required this.id,
    required this.titulo,
    required this.detalle,
    required this.gravedad,
    this.accion = AccionRevision.ninguna,
    this.puntos = 0,
    this.apps = const [],
  });
  final String id;
  final String titulo;
  final String detalle;
  final Gravedad gravedad;
  final AccionRevision accion;

  /// Puntos que resta a la puntuación de salud.
  final int puntos;
  final List<UsoApp> apps;
}

class ResultadoRevision {
  const ResultadoRevision(this.hallazgos);
  final List<Hallazgo> hallazgos;

  /// 0-100. Es una lista de verificación: cuenta cuántas cosas están en orden, no mide la "velocidad".
  int get puntuacion => (100 - hallazgos.fold<int>(0, (s, h) => s + h.puntos)).clamp(0, 100);

  List<Hallazgo> get pendientes =>
      hallazgos.where((h) => h.gravedad != Gravedad.bien).toList()
        ..sort((a, b) => b.gravedad.index.compareTo(a.gravedad.index));
  List<Hallazgo> get enOrden => hallazgos.where((h) => h.gravedad == Gravedad.bien).toList();
}

const _mb = 1024 * 1024;

/// Reglas de la revisión. Cada una se basa en algo que Android informa y que de verdad
/// afecta la fluidez, la batería o la seguridad. Nada de "boost".
ResultadoRevision revisar({
  required Almacenamiento almacenamiento,
  required Bateria? bateria,
  required EstadoSistema sistema,
  required List<UsoApp>? apps30Dias, // null = sin acceso a datos de uso
  required DateTime ahora,
  String? paquetePropio,
}) {
  final h = <Hallazgo>[];
  String pct(double f) => '${(f * 100).round()} %';

  // 1. Espacio libre: con poco espacio el almacenamiento escribe más lento y el sistema no puede
  //    guardar cachés ni actualizaciones.
  final libre = almacenamiento.total == 0 ? 1.0 : almacenamiento.libre / almacenamiento.total;
  if (libre < 0.10) {
    h.add(Hallazgo(
      id: 'espacio',
      titulo: 'Queda poco espacio (${pct(libre)} libre)',
      detalle: 'Con menos del 10 % libre, Android escribe más lento y puede fallar al actualizar apps. '
          'Libera espacio con las herramientas de Limpiar.',
      gravedad: Gravedad.importante,
      accion: AccionRevision.limpiar,
      puntos: 25,
    ));
  } else if (libre < 0.15) {
    h.add(Hallazgo(
      id: 'espacio',
      titulo: 'El espacio libre está justo (${pct(libre)})',
      detalle: 'Conviene mantener al menos un 15 % libre para que el sistema trabaje con holgura.',
      gravedad: Gravedad.sugerencia,
      accion: AccionRevision.limpiar,
      puntos: 10,
    ));
  } else {
    h.add(Hallazgo(
      id: 'espacio',
      titulo: 'Espacio libre suficiente (${pct(libre)})',
      detalle: 'Hay espacio de sobra para que el sistema funcione bien.',
      gravedad: Gravedad.bien,
    ));
  }

  // 2. Temperatura: cuando el teléfono se calienta, Android baja el rendimiento a propósito.
  final temp = bateria?.temperaturaC ?? 0;
  if (sistema.termico >= 2 || temp >= 42) {
    h.add(Hallazgo(
      id: 'temperatura',
      titulo: 'El teléfono está caliente',
      detalle: 'Android reduce el rendimiento para protegerlo. Quítale la funda, evita usarlo mientras carga '
          'o al sol, y cierra los juegos o la cámara un rato.',
      gravedad: Gravedad.importante,
      puntos: 15,
    ));
  } else if (sistema.termico == 1 || temp >= 38) {
    h.add(const Hallazgo(
      id: 'temperatura',
      titulo: 'Temperatura algo elevada',
      detalle: 'Todavía no limita el rendimiento, pero si sigue subiendo el sistema irá más lento.',
      gravedad: Gravedad.sugerencia,
      puntos: 5,
    ));
  } else {
    h.add(const Hallazgo(
      id: 'temperatura',
      titulo: 'Temperatura normal',
      detalle: 'No hay limitación de rendimiento por calor.',
      gravedad: Gravedad.bien,
    ));
  }

  // 3. Animaciones: la mitad de duración hace que todo se sienta más ágil (efecto medible).
  final escala = sistema.escalaAnimacion;
  if (escala > 0.5) {
    h.add(Hallazgo(
      id: 'animaciones',
      titulo: 'Animaciones a velocidad normal (${_escala(escala)})',
      detalle: sistema.puedeEscribir
          ? 'Bajarlas a 0,5x hace que abrir apps y cambiar de pantalla dure la mitad. No cambia la potencia del '
              'procesador, pero el teléfono se siente más ágil. Puedes volver a 1x cuando quieras.'
          : 'Bajarlas a 0,5x hace que las transiciones duren la mitad. Se cambia en Opciones de desarrollador '
              '(o con un toque si activas el modo avanzado por ADB).',
      gravedad: Gravedad.sugerencia,
      accion: AccionRevision.animaciones,
      puntos: 10,
    ));
  } else {
    h.add(Hallazgo(
      id: 'animaciones',
      titulo: escala == 0 ? 'Animaciones desactivadas' : 'Animaciones rápidas (${_escala(escala)})',
      detalle: 'Las transiciones ya son cortas.',
      gravedad: Gravedad.bien,
      accion: AccionRevision.animaciones,
    ));
  }

  // 4. Ahorro de batería: limita el rendimiento a cambio de autonomía (es una elección válida).
  if (sistema.ahorroBateria) {
    h.add(const Hallazgo(
      id: 'ahorro',
      titulo: 'Ahorro de batería activado',
      detalle: 'Limita el procesador y la actividad en segundo plano para que la batería dure más. '
          'Si buscas fluidez y tienes carga suficiente, desactívalo.',
      gravedad: Gravedad.sugerencia,
      accion: AccionRevision.ahorroBateria,
      puntos: 5,
    ));
  }

  // 5. Fondo animado: dibuja en todo momento y gasta batería y procesador.
  if (sistema.fondoAnimado) {
    h.add(const Hallazgo(
      id: 'fondo',
      titulo: 'Usas un fondo de pantalla animado',
      detalle: 'Se dibuja continuamente y consume batería y procesador. Un fondo estático es más liviano.',
      gravedad: Gravedad.sugerencia,
      accion: AccionRevision.fondo,
      puntos: 5,
    ));
  }

  // 6. Parche de seguridad.
  final parche = sistema.parcheSeguridad;
  if (parche != null) {
    final dias = ahora.difference(parche).inDays;
    if (dias > 365) {
      h.add(Hallazgo(
        id: 'parche',
        titulo: 'Parche de seguridad de hace más de un año',
        detalle: 'Tu teléfono tiene el parche del ${_fecha(parche)}. Busca una actualización del sistema; '
            'las actualizaciones también corrigen fallas de rendimiento.',
        gravedad: Gravedad.importante,
        accion: AccionRevision.actualizar,
        puntos: 15,
      ));
    } else if (dias > 180) {
      h.add(Hallazgo(
        id: 'parche',
        titulo: 'Parche de seguridad algo antiguo',
        detalle: 'Es del ${_fecha(parche)}. Revisa si hay una actualización del sistema disponible.',
        gravedad: Gravedad.sugerencia,
        accion: AccionRevision.actualizar,
        puntos: 10,
      ));
    } else {
      h.add(Hallazgo(
        id: 'parche',
        titulo: 'Seguridad al día',
        detalle: 'Parche del ${_fecha(parche)}.',
        gravedad: Gravedad.bien,
      ));
    }
  }

  // 7. Días sin reiniciar.
  final diasEncendido = sistema.encendido.inDays;
  if (diasEncendido >= 7) {
    h.add(Hallazgo(
      id: 'reinicio',
      titulo: 'Llevas $diasEncendido días sin reiniciar',
      detalle: 'Reiniciar de vez en cuando cierra procesos que quedaron colgados y aplica actualizaciones pendientes.',
      gravedad: Gravedad.sugerencia,
      puntos: 5,
    ));
  }

  // 8 y 9. Apps (requieren acceso a datos de uso).
  if (apps30Dias == null) {
    h.add(const Hallazgo(
      id: 'apps',
      titulo: 'Revisa tus apps sin usar',
      detalle: 'Activa "Acceso a datos de uso" para que Optimo encuentre apps que no abres hace un mes y '
          'apps con mucha caché.',
      gravedad: Gravedad.sugerencia,
      accion: AccionRevision.accesoUso,
    ));
  } else {
    final limite = ahora.subtract(const Duration(days: 30));
    final sinUso = [
      for (final a in apps30Dias)
        if (!a.sistema &&
            a.paquete != paquetePropio &&
            a.tiempoPrimerPlanoMs == 0 &&
            (a.ultimoUso == null || a.ultimoUso!.isBefore(limite)))
          a,
    ]..sort((a, b) => (b.bytesTotal ?? 0).compareTo(a.bytesTotal ?? 0));
    if (sinUso.isNotEmpty) {
      final bytes = sinUso.fold<int>(0, (s, a) => s + (a.bytesTotal ?? 0));
      h.add(Hallazgo(
        id: 'sinUso',
        titulo: '${sinUso.length} ${sinUso.length == 1 ? 'app sin usar' : 'apps sin usar'} en 30 días',
        detalle: 'Ocupan ${_mbTexto(bytes)} y algunas siguen activas en segundo plano. Desinstala las que no '
            'necesites desde su página en Ajustes.',
        gravedad: Gravedad.sugerencia,
        accion: AccionRevision.verApps,
        puntos: sinUso.length >= 5 ? 10 : 5,
        apps: sinUso,
      ));
    } else {
      h.add(const Hallazgo(
        id: 'sinUso',
        titulo: 'No hay apps olvidadas',
        detalle: 'Todas tus apps se usaron en el último mes.',
        gravedad: Gravedad.bien,
      ));
    }
    final caches = [
      for (final a in apps30Dias)
        if ((a.bytesCache ?? 0) >= 200 * _mb && a.paquete != paquetePropio) a,
    ]..sort((a, b) => (b.bytesCache ?? 0).compareTo(a.bytesCache ?? 0));
    if (caches.isNotEmpty) {
      h.add(Hallazgo(
        id: 'caches',
        titulo: '${caches.length} ${caches.length == 1 ? 'app con caché grande' : 'apps con caché grande'}',
        detalle: 'La caché se vuelve a crear con el uso, pero borrarla libera espacio de inmediato. Hazlo desde '
            'la página de la app en Ajustes (Almacenamiento > Borrar caché).',
        gravedad: Gravedad.sugerencia,
        accion: AccionRevision.verCaches,
        puntos: (caches.length * 5).clamp(5, 15),
        apps: caches,
      ));
    }
  }
  return ResultadoRevision(h);
}

String _escala(double e) => '${e.toStringAsFixed(e == e.roundToDouble() ? 0 : 1).replaceAll('.', ',')}x';

String _fecha(DateTime f) => '${f.day.toString().padLeft(2, '0')}/${f.month.toString().padLeft(2, '0')}/${f.year}';

String _mbTexto(int b) => b >= 1024 * _mb
    ? '${(b / (1024 * _mb)).toStringAsFixed(1).replaceAll('.', ',')} GB'
    : '${(b / _mb).round()} MB';
