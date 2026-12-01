import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/meses.dart';
import '../comun/lista_seleccion.dart';
import '../comun/miniatura.dart';
import '../comun/permiso_medios.dart';
import '../providers.dart';

/// Capturas de pantalla o videos antiguos, agrupados por mes.
class MesesPage extends ConsumerWidget {
  const MesesPage.capturas({super.key}) : capturas = true;
  const MesesPage.videos({super.key}) : capturas = false;
  final bool capturas;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: Text(capturas ? 'Capturas de pantalla' : 'Videos antiguos')),
        body: PermisoMedios(child: _Contenido(capturas)),
      );
}

class _Contenido extends ConsumerWidget {
  const _Contenido(this.capturas);
  final bool capturas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final grupos = ref.watch(capturas ? capturasProvider : videosAntiguosProvider);
    final meses = ref.watch(ajustesProvider.select((a) => a.mesesVideos));
    return switch (grupos) {
      AsyncData(:final value) when value.isEmpty => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              capturas ? 'No encontramos capturas de pantalla.' : 'No hay videos de hace más de $meses meses.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      AsyncData(:final value) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              capturas
                  ? 'Las capturas suelen servir un momento y luego se olvidan. Revisa mes por mes.'
                  : 'Videos de hace más de $meses meses (cámbialo en Ajustes). Respáldalos antes si los quieres conservar.',
              style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            for (final g in value) ...[
              Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => _DetalleMes(grupo: g, capturas: capturas)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(
                          child: Text(
                            fmtMes(g.anio, g.mes).replaceFirstMapped(RegExp('^.'), (m) => m[0]!.toUpperCase()),
                            style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        Text('${g.archivos.length} · ${fmtBytes(g.bytes)}'),
                        const Icon(Icons.chevron_right),
                      ]),
                      const SizedBox(height: 10),
                      Row(children: [
                        for (final a in g.archivos.take(5))
                          Padding(padding: const EdgeInsets.only(right: 6), child: Miniatura(a, lado: 52, radio: 10)),
                        if (g.archivos.length > 5)
                          Text('+${g.archivos.length - 5}', style: t.textTheme.labelLarge),
                      ]),
                    ]),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      AsyncError(:final error) => Center(child: Text('No se pudo buscar: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _DetalleMes extends ConsumerWidget {
  const _DetalleMes({required this.grupo, required this.capturas});
  final GrupoMes grupo;
  final bool capturas;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Se relee del provider para reflejar lo que se vaya borrando.
    final grupos = ref.watch(capturas ? capturasProvider : videosAntiguosProvider).value;
    final actual = grupos?.where((g) => g.anio == grupo.anio && g.mes == grupo.mes).firstOrNull;
    final archivos = actual?.archivos ?? (grupos == null ? grupo.archivos : const <ArchivoMedio>[]);
    return Scaffold(
      appBar: AppBar(title: Text(fmtMes(grupo.anio, grupo.mes))),
      body: archivos.isEmpty
          ? const Center(child: Text('Ya no queda nada de este mes.'))
          : ListaSeleccion(
              archivos: archivos,
              origen: capturas ? OrigenLimpieza.capturas : OrigenLimpieza.videosAntiguos,
              seleccionarTodo: capturas,
            ),
    );
  }
}
