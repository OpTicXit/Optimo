import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/logica/bateria_salud.dart';
import '../domain/logica/pantalla.dart';
import '../domain/logica/rendimiento.dart';
import '../domain/ajustes.dart';
import '../domain/entidades.dart';
import '../domain/logica/analizador.dart';
import '../domain/logica/duplicados.dart';
import '../domain/logica/meses.dart';
import '../domain/logica/novedades.dart';
import '../domain/logica/revision.dart';
import '../domain/servicios.dart';

// --- servicios (se sobrescriben en main() y en las pruebas) ---
final servicioDispositivoProvider = Provider<ServicioDispositivo>((_) => throw UnimplementedError());
final servicioMediosProvider = Provider<ServicioMedios>((_) => throw UnimplementedError());
final servicioAppsProvider = Provider<ServicioApps>((_) => throw UnimplementedError());
final servicioPermisosProvider = Provider<ServicioPermisos>((_) => throw UnimplementedError());
final servicioRevisionProvider = Provider<ServicioRevision>((_) => throw UnimplementedError());
final servicioCacheProvider = Provider<ServicioCache>((_) => throw UnimplementedError());
final servicioActualizacionesProvider = Provider<ServicioActualizaciones>((_) => throw UnimplementedError());
final servicioRendimientoProvider = Provider<ServicioRendimiento>((_) => throw UnimplementedError());
final servicioBenchmarkProvider = Provider<ServicioBenchmark>((_) => throw UnimplementedError());
final ejecutorAnalisisProvider = Provider<EjecutorAnalisis>((_) => throw UnimplementedError());
final repoHistorialProvider = Provider<RepositorioHistorial>((_) => throw UnimplementedError());
final repoAjustesProvider = Provider<RepositorioAjustes>((_) => AjustesEnMemoria());

// --- ajustes ---
class AjustesNotifier extends Notifier<Ajustes> {
  @override
  Ajustes build() => ref.read(repoAjustesProvider).leer();

  Future<void> cambiar(Ajustes Function(Ajustes) f) async {
    state = f(state);
    await ref.read(repoAjustesProvider).guardar(state);
  }
}

final ajustesProvider = NotifierProvider<AjustesNotifier, Ajustes>(AjustesNotifier.new);

// --- panel ---
final almacenamientoProvider = FutureProvider<Almacenamiento>((ref) => ref.watch(servicioDispositivoProvider).almacenamiento());
final memoriaProvider = FutureProvider<Memoria>((ref) => ref.watch(servicioDispositivoProvider).memoria());
final bateriaProvider = FutureProvider<Bateria>((ref) => ref.watch(servicioDispositivoProvider).bateria());
final infoProvider = FutureProvider<InfoDispositivo>((ref) => ref.watch(servicioDispositivoProvider).info());
/// Se lee una sola vez por sesión: Android borra el archivo al entregarlo.
final ultimoErrorProvider = FutureProvider<String?>((ref) => ref.watch(servicioDispositivoProvider).ultimoError());

final pantallaProvider = FutureProvider<InfoPantalla>((ref) => ref.watch(servicioDispositivoProvider).pantalla());
final estadoRendimientoProvider =
    FutureProvider.autoDispose<EstadoRendimiento>((ref) => ref.watch(servicioRendimientoProvider).estado());

/// Se relee cada pocos segundos mientras la pantalla de batería está abierta.
final detalleBateriaProvider =
    FutureProvider.autoDispose<DetalleBateria>((ref) => ref.watch(servicioDispositivoProvider).bateriaDetalle());

// --- permisos ---
class PermisoMediosNotifier extends AsyncNotifier<EstadoPermiso> {
  @override
  Future<EstadoPermiso> build() => ref.read(servicioPermisosProvider).estadoMedios();

  Future<void> pedir() async {
    final s = ref.read(servicioPermisosProvider);
    final actual = state.value;
    if (actual == EstadoPermiso.bloqueado) {
      await s.abrirAjustesApp();
      return;
    }
    state = AsyncData(await s.pedirMedios());
  }

  Future<void> revisar() async => state = AsyncData(await ref.read(servicioPermisosProvider).estadoMedios());
}

final permisoMediosProvider = AsyncNotifierProvider<PermisoMediosNotifier, EstadoPermiso>(PermisoMediosNotifier.new);

bool _puedeLeer(EstadoPermiso? e) => e == EstadoPermiso.concedido || e == EstadoPermiso.parcial;

// --- medios ---
final categoriasProvider = FutureProvider<List<ResumenCategoria>>((ref) async {
  if (!_puedeLeer(await ref.watch(permisoMediosProvider.future))) return const [];
  return ref.watch(servicioMediosProvider).categorias();
});

final grandesProvider = FutureProvider<List<ArchivoMedio>>((ref) async {
  if (!_puedeLeer(await ref.watch(permisoMediosProvider.future))) return const [];
  final mb = ref.watch(ajustesProvider.select((a) => a.umbralGrandesMb));
  return ref.watch(servicioMediosProvider).archivosGrandes(mb * 1024 * 1024);
});

final whatsappProvider = FutureProvider<List<ArchivoMedio>>((ref) async {
  if (!_puedeLeer(await ref.watch(permisoMediosProvider.future))) return const [];
  return ref.watch(servicioMediosProvider).whatsapp();
});

final capturasProvider = FutureProvider<List<GrupoMes>>((ref) async {
  if (!_puedeLeer(await ref.watch(permisoMediosProvider.future))) return const [];
  return agruparPorMes(await ref.watch(servicioMediosProvider).capturas());
});

final videosAntiguosProvider = FutureProvider<List<GrupoMes>>((ref) async {
  if (!_puedeLeer(await ref.watch(permisoMediosProvider.future))) return const [];
  final meses = ref.watch(ajustesProvider.select((a) => a.mesesVideos));
  final corte = haceMeses(DateTime.now(), meses);
  return agruparPorMes(await ref.watch(servicioMediosProvider).videosAnteriores(corte));
});

final miniaturaProvider = FutureProvider.family<List<int>?, (String, int)>(
  (ref, a) => ref.watch(servicioMediosProvider).miniatura(a.$1, a.$2),
);

// --- análisis de duplicados ---
sealed class EstadoAnalisis {
  const EstadoAnalisis();
}

class AnalisisInactivo extends EstadoAnalisis {
  const AnalisisInactivo();
}

class AnalisisEnCurso extends EstadoAnalisis {
  const AnalisisEnCurso(this.progreso);
  final ProgresoAnalisis? progreso;
}

class AnalisisListo extends EstadoAnalisis {
  const AnalisisListo(this.resultado);
  final ResultadoDuplicados resultado;
}

class AnalisisError extends EstadoAnalisis {
  const AnalisisError(this.mensaje);
  final String mensaje;
}

class AnalisisNotifier extends Notifier<EstadoAnalisis> {
  StreamSubscription<Object>? _sub;

  @override
  EstadoAnalisis build() {
    ref.onDispose(() => _sub?.cancel());
    return const AnalisisInactivo();
  }

  Future<void> iniciar() async {
    await _sub?.cancel();
    state = const AnalisisEnCurso(null);
    try {
      final imagenes = await ref.read(servicioMediosProvider).imagenes();
      final umbral = ref.read(ajustesProvider).sensibilidad;
      _sub = ref.read(ejecutorAnalisisProvider).analizar(imagenes, umbral: umbral).listen(
        (e) {
          if (e is ProgresoAnalisis) state = AnalisisEnCurso(e);
          if (e is ResultadoDuplicados) state = AnalisisListo(e);
        },
        onError: (Object e) => state = AnalisisError('$e'),
      );
    } catch (e) {
      state = AnalisisError('$e');
    }
  }

  Future<void> cancelar() async {
    await _sub?.cancel();
    _sub = null;
    state = const AnalisisInactivo();
  }

  /// Quita del resultado los archivos que ya se borraron.
  void quitar(Iterable<ArchivoMedio> borrados) {
    final s = state;
    if (s is! AnalisisListo) return;
    final fuera = borrados.toSet();
    List<GrupoDuplicados> filtrar(List<GrupoDuplicados> g) => [
          for (final x in g)
            if (x.archivos.where((a) => !fuera.contains(a)).length > 1)
              GrupoDuplicados(
                archivos: x.archivos.where((a) => !fuera.contains(a)).toList(),
                exacto: x.exacto,
                conservar: fuera.contains(x.conservar)
                    ? x.archivos.firstWhere((a) => !fuera.contains(a))
                    : x.conservar,
              ),
        ];
    state = AnalisisListo(ResultadoDuplicados(
      exactos: filtrar(s.resultado.exactos),
      parecidas: filtrar(s.resultado.parecidas),
      analizadas: s.resultado.analizadas - fuera.length,
    ));
  }
}

final analisisProvider = NotifierProvider<AnalisisNotifier, EstadoAnalisis>(AnalisisNotifier.new);

// --- historial ---
class HistorialNotifier extends Notifier<List<RegistroLimpieza>> {
  @override
  List<RegistroLimpieza> build() => ref.read(repoHistorialProvider).todos();

  Future<void> agregar(RegistroLimpieza r) async {
    await ref.read(repoHistorialProvider).agregar(r);
    state = ref.read(repoHistorialProvider).todos();
  }

  Future<void> borrarTodo() async {
    await ref.read(repoHistorialProvider).borrarTodo();
    state = const [];
  }
}

final historialProvider = NotifierProvider<HistorialNotifier, List<RegistroLimpieza>>(HistorialNotifier.new);

final totalLiberadoProvider = Provider<int>((ref) => ref.watch(historialProvider).fold(0, (s, r) => s + r.bytes));

// --- apps ---
final accesoUsoProvider = FutureProvider<bool>((ref) => ref.watch(servicioAppsProvider).tieneAccesoUso());

enum PeriodoUso { hoy, semana }

final usoAppsProvider = FutureProvider.family<List<UsoApp>, PeriodoUso>((ref, periodo) async {
  if (!await ref.watch(accesoUsoProvider.future)) return const [];
  final ahora = DateTime.now();
  final desde = periodo == PeriodoUso.hoy
      ? DateTime(ahora.year, ahora.month, ahora.day)
      : ahora.subtract(const Duration(days: 7));
  return ref.watch(servicioAppsProvider).uso(desde);
});

// --- navegación ---
class PestanaNotifier extends Notifier<int> {
  PestanaNotifier([this._inicial = 0]);
  final int _inicial;
  @override
  int build() => _inicial;
  void ir(int i) => state = i;
}

final pestanaProvider = NotifierProvider<PestanaNotifier, int>(PestanaNotifier.new);

// --- revisión del teléfono ---
final estadoSistemaProvider = FutureProvider<EstadoSistema>((ref) => ref.watch(servicioRevisionProvider).estado());

/// Ejecuta la revisión completa. Se recalcula al invalidar (botón "Revisar de nuevo").
final revisionProvider = FutureProvider<ResultadoRevision>((ref) async {
  // Todas las lecturas a la vez: no dependen entre sí.
  Future<T?> opcional<T>(Future<T> f) => f.then<T?>((v) => v).catchError((Object _) => null);
  final (alm, sistema, bat, apps) = await (
    ref.watch(almacenamientoProvider.future),
    ref.watch(estadoSistemaProvider.future),
    opcional(ref.watch(bateriaProvider.future)),
    ref.watch(accesoUsoProvider.future).then((acceso) async => acceso ? await ref.watch(apps30DiasProvider.future) : null),
  ).wait;
  return revisar(
    almacenamiento: alm,
    bateria: bat,
    sistema: sistema,
    apps30Dias: apps,
    ahora: DateTime.now(),
    paquetePropio: 'com.opticxit.optimo',
  );
});

// --- caché, actualizaciones y novedades ---
final shizukuProvider = FutureProvider<EstadoShizuku>((ref) => ref.watch(servicioCacheProvider).estado());

final actualizacionProvider =
    FutureProvider<EstadoActualizacion>((ref) => ref.watch(servicioActualizacionesProvider).buscar());

final versionProvider = FutureProvider<(String, String)>((ref) => ref.watch(servicioActualizacionesProvider).versionActual());

/// Se sobrescribe en las pruebas; en la app se lee de assets/novedades.json.
final novedadesProvider = FutureProvider<List<Novedad>>((ref) async => const []);

/// Apps (últimos 30 días) para las pantallas de apps sin usar y caché.
final apps30DiasProvider = FutureProvider<List<UsoApp>>((ref) async {
  if (!await ref.watch(accesoUsoProvider.future)) return const [];
  return ref.watch(servicioAppsProvider).uso(DateTime.now().subtract(const Duration(days: 30)));
});
