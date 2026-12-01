import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entidades.dart';
import '../../domain/logica/mantenimiento.dart';
import '../../domain/logica/revision.dart';
import '../../domain/servicios.dart';
import '../providers.dart';

/// Cada revisión del análisis completo (para la lista animada).
enum EtapaAnalisis { hardware, bateria, almacenamiento, sistema, apps, archivos }

const nombresEtapa = {
  EtapaAnalisis.hardware: 'Hardware: procesador, memoria y pantalla',
  EtapaAnalisis.bateria: 'Batería: salud, temperatura y carga',
  EtapaAnalisis.almacenamiento: 'Almacenamiento y caché',
  EtapaAnalisis.sistema: 'Sistema: Android, seguridad y ajustes',
  EtapaAnalisis.apps: 'Apps: uso, tamaño y apps olvidadas',
  EtapaAnalisis.archivos: 'Archivos: grandes y capturas',
};

class Analisis {
  const Analisis({
    required this.hardware,
    required this.info,
    required this.memoria,
    required this.bateria,
    required this.almacenamiento,
    required this.sistema,
    required this.shizuku,
    required this.revision,
    required this.cacheTotal,
    required this.archivosGrandes,
    required this.bytesGrandes,
    required this.capturas,
    required this.plan,
  });
  final Hardware? hardware;
  final InfoDispositivo? info;
  final Memoria? memoria;
  final Bateria? bateria;
  final Almacenamiento almacenamiento;
  final EstadoSistema sistema;
  final EstadoShizuku shizuku;
  final ResultadoRevision revision;
  final int cacheTotal;
  final int? archivosGrandes;
  final int bytesGrandes;
  final int? capturas;
  final List<PasoPlan> plan;
}

class ResultadoPaso {
  const ResultadoPaso(this.paso, this.ok, this.duracion);
  final PasoMantenimiento paso;
  final bool ok;
  final Duration duracion;
}

sealed class EstadoMantenimiento {
  const EstadoMantenimiento();
}

class MantInicio extends EstadoMantenimiento {
  const MantInicio();
}

class MantAnalizando extends EstadoMantenimiento {
  const MantAnalizando(this.hechas);
  final Set<EtapaAnalisis> hechas;
}

class MantPlan extends EstadoMantenimiento {
  const MantPlan(this.analisis);
  final Analisis analisis;
}

class MantAplicando extends EstadoMantenimiento {
  const MantAplicando(this.analisis, this.pasos, this.actual, this.hechos);
  final Analisis analisis;
  final List<PasoMantenimiento> pasos;
  final PasoMantenimiento? actual;
  final List<ResultadoPaso> hechos;
}

class MantInforme extends EstadoMantenimiento {
  const MantInforme(this.analisis, this.informe, this.resultados);
  final Analisis analisis;
  final Informe informe;
  final List<ResultadoPaso> resultados;
}

class MantenimientoNotifier extends Notifier<EstadoMantenimiento> {
  @override
  EstadoMantenimiento build() => const MantInicio();

  Future<T?> _intentar<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return null;
    }
  }

  int _cache(List<UsoApp> apps) => apps.fold<int>(0, (s, a) => s + (a.bytesCache ?? 0));

  void _marcar(EtapaAnalisis e) {
    final s = state;
    state = MantAnalizando({if (s is MantAnalizando) ...s.hechas, e});
  }

  Future<void> analizar() async {
    state = const MantAnalizando({});
    final disp = ref.read(servicioDispositivoProvider);
    // Se descartan lecturas viejas para que el análisis sea de este momento.
    for (final p in [
      almacenamientoProvider, memoriaProvider, bateriaProvider, estadoSistemaProvider, shizukuProvider,
      accesoUsoProvider, apps30DiasProvider, revisionProvider, grandesProvider, capturasProvider,
    ]) {
      ref.invalidate(p);
    }
    final hardware = await _intentar(disp.hardware);
    final info = await _intentar(() => ref.read(infoProvider.future));
    final memoria = await _intentar(() => ref.read(memoriaProvider.future));
    _marcar(EtapaAnalisis.hardware);
    final bateria = await _intentar(() => ref.read(bateriaProvider.future));
    _marcar(EtapaAnalisis.bateria);
    final alm = await ref.read(almacenamientoProvider.future);
    final apps = await _intentar(() => ref.read(apps30DiasProvider.future)) ?? const <UsoApp>[];
    _marcar(EtapaAnalisis.almacenamiento);
    final sistema = await ref.read(estadoSistemaProvider.future);
    final shizuku = await _intentar(() => ref.read(shizukuProvider.future)) ??
        const EstadoShizuku(instalado: false, activo: false, permitido: false);
    _marcar(EtapaAnalisis.sistema);
    final revision = await ref.read(revisionProvider.future);
    _marcar(EtapaAnalisis.apps);
    final permiso = await _intentar(() => ref.read(permisoMediosProvider.future));
    List<ArchivoMedio>? grandes;
    int? capturas;
    if (permiso == EstadoPermiso.concedido || permiso == EstadoPermiso.parcial) {
      grandes = await _intentar(() => ref.read(grandesProvider.future));
      capturas = (await _intentar(() => ref.read(capturasProvider.future)))?.fold<int>(0, (s, g) => s + g.archivos.length);
    }
    _marcar(EtapaAnalisis.archivos);
    final cache = _cache(apps);
    state = MantPlan(Analisis(
      hardware: hardware,
      info: info,
      memoria: memoria,
      bateria: bateria,
      almacenamiento: alm,
      sistema: sistema,
      shizuku: shizuku,
      revision: revision,
      cacheTotal: cache,
      archivosGrandes: grandes?.length,
      bytesGrandes: grandes?.fold<int>(0, (s, a) => s + a.tamano) ?? 0,
      capturas: capturas,
      plan: planMantenimiento(
        cacheTotal: cache,
        escalaAnimacion: sistema.escalaAnimacion,
        puedeEscribirAjustes: sistema.puedeEscribir,
        shizuku: shizuku,
        bateria: bateria,
      ),
    ));
  }

  Future<Fotografia> _foto() async {
    for (final p in [almacenamientoProvider, memoriaProvider, apps30DiasProvider, estadoSistemaProvider, revisionProvider]) {
      ref.invalidate(p);
    }
    final alm = await ref.read(almacenamientoProvider.future);
    final mem = await _intentar(() => ref.read(memoriaProvider.future));
    final apps = await _intentar(() => ref.read(apps30DiasProvider.future)) ?? const <UsoApp>[];
    final rev = await _intentar(() => ref.read(revisionProvider.future));
    return Fotografia(libre: alm.libre, cache: _cache(apps), ramDisponible: mem?.disponible ?? 0, puntuacion: rev?.puntuacion ?? 0);
  }

  Future<void> aplicar(Set<PasoMantenimiento> elegidos) async {
    final s = state;
    if (s is! MantPlan) return;
    final a = s.analisis;
    final pasos = [for (final p in PasoMantenimiento.values) if (elegidos.contains(p)) p];
    final antes = Fotografia(
      libre: a.almacenamiento.libre,
      cache: a.cacheTotal,
      ramDisponible: a.memoria?.disponible ?? 0,
      puntuacion: a.revision.puntuacion,
    );
    final hechos = <ResultadoPaso>[];
    final cache = ref.read(servicioCacheProvider);
    for (final p in pasos) {
      state = MantAplicando(a, pasos, p, [...hechos]);
      final inicio = DateTime.now();
      bool ok;
      switch (p) {
        case PasoMantenimiento.borrarCaches:
          ok = (await _intentar(() => cache.ejecutar(ComandoShizuku.borrarCaches)))?.ok ?? false;
        case PasoMantenimiento.animaciones:
          ok = a.sistema.puedeEscribir
              ? await _intentar(() => ref.read(servicioRevisionProvider).fijarAnimaciones(0.5)) ?? false
              : (await _intentar(() => cache.ejecutar(ComandoShizuku.animaciones05)))?.ok ?? false;
        case PasoMantenimiento.optimizarApps:
          ok = (await _intentar(() => cache.ejecutar(ComandoShizuku.optimizarApps)))?.ok ?? false;
        case PasoMantenimiento.cerrarSegundoPlano:
          ok = (await _intentar(() => cache.ejecutar(ComandoShizuku.cerrarSegundoPlano)))?.ok ?? false;
      }
      hechos.add(ResultadoPaso(p, ok, DateTime.now().difference(inicio)));
    }
    state = MantAplicando(a, pasos, null, [...hechos]);
    final despues = await _foto();
    final informe = Informe(antes, despues);
    if (informe.cacheLiberada > 0) {
      await ref.read(historialProvider.notifier).agregar(RegistroLimpieza(
            fecha: DateTime.now(),
            bytes: informe.cacheLiberada,
            cantidad: 1,
            origen: OrigenLimpieza.cache,
          ));
    }
    ref.invalidate(shizukuProvider);
    state = MantInforme(a, informe, hechos);
  }

  void reiniciar() => state = const MantInicio();
}

final mantenimientoProvider =
    NotifierProvider<MantenimientoNotifier, EstadoMantenimiento>(MantenimientoNotifier.new);

/// Cerrar apps en segundo plano (Shizuku) y medir la RAM disponible antes y después.
Future<(int, int, bool)> cerrarSegundoPlano(WidgetRef ref) async {
  final disp = ref.read(servicioDispositivoProvider);
  final antes = (await disp.memoria()).disponible;
  final r = await ref.read(servicioCacheProvider).ejecutar(ComandoShizuku.cerrarSegundoPlano);
  await Future<void>.delayed(const Duration(milliseconds: 800));
  final despues = (await disp.memoria()).disponible;
  ref.invalidate(memoriaProvider);
  return (antes, despues, r.ok);
}
