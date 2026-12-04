import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/logica/desarrollador.dart';
import '../../domain/logica/perfiles.dart';
import '../providers.dart';

/// Valores actuales de todos los ajustes que Optimo puede cambiar. null si falta Shizuku.
final valoresSistemaProvider = FutureProvider.autoDispose<Map<String, String?>?>(
  (ref) => ref.watch(servicioCacheProvider).leerAjustes(clavesRestaurables),
);

/// Guarda el valor original de cada ajuste antes de cambiarlo por primera vez (también los que
/// se agregaron en versiones nuevas), para poder restaurarlo después.
Future<Map<String, String?>> asegurarOriginales(WidgetRef ref) async {
  final guardados = ref.read(ajustesProvider).originalesSistema ?? const <String, String?>{};
  final faltan = [for (final c in clavesRestaurables) if (!guardados.containsKey(c)) c];
  if (faltan.isEmpty) return guardados;
  final leidos = await ref.read(servicioCacheProvider).leerAjustes(faltan);
  if (leidos == null) return guardados;
  final todos = {...guardados, ...leidos};
  await ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(originalesSistema: todos));
  return todos;
}

/// Aplica cambios guardando antes los originales. Devuelve cuántos aceptó el teléfono.
Future<int> aplicarCambios(WidgetRef ref, List<CambioAjuste> cambios) async {
  await asegurarOriginales(ref);
  final servicio = ref.read(servicioCacheProvider);
  var ok = 0;
  for (final c in cambios) {
    if (await servicio.escribirAjuste(c.clave, c.valor)) ok++;
  }
  ref
    ..invalidate(valoresSistemaProvider)
    ..invalidate(estadoSistemaProvider)
    ..invalidate(revisionProvider);
  return ok;
}

/// Vuelve todo a como estaba antes de Optimo (ajustes, perfil y modos de juego).
Future<void> restaurarTodo(WidgetRef ref) async {
  final a = ref.read(ajustesProvider);
  final originales = a.originalesSistema;
  if (originales == null) return;
  await aplicarCambios(ref, cambiosRestaurar(originales));
  for (final p in a.modosJuego.keys) {
    await ref.read(servicioCacheProvider).modoJuego(p, 'standard');
  }
  await ref.read(ajustesProvider.notifier).cambiar(
        (x) => x.copyWith(borrarOriginales: true, borrarPerfil: true, modosJuego: const {}),
      );
}
