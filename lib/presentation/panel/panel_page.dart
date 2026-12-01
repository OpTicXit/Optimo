import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../ajustes/ajustes_page.dart';
import '../comun/tarjeta.dart';
import '../limpiar/categorias_page.dart';
import '../providers.dart';
import '../novedades/novedades_page.dart';
import '../apps/cache_page.dart';
import '../mantenimiento/mantenimiento_notifier.dart';
import '../mantenimiento/mantenimiento_page.dart';
import '../revision/revision_page.dart';

/// Panel: almacenamiento, batería, RAM (informativa) y datos del equipo.
class PanelPage extends ConsumerStatefulWidget {
  const PanelPage({super.key});

  @override
  ConsumerState<PanelPage> createState() => _PanelPageState();
}

class _PanelPageState extends ConsumerState<PanelPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // La batería y la RAM cambian solas: se releen cada 20 s mientras el panel está abierto.
    _timer = Timer.periodic(const Duration(seconds: 20), (_) {
      ref
        ..invalidate(bateriaProvider)
        ..invalidate(memoriaProvider);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refrescar() async {
    ref
      ..invalidate(almacenamientoProvider)
      ..invalidate(bateriaProvider)
      ..invalidate(memoriaProvider)
      ..invalidate(estadoSistemaProvider)
      ..invalidate(revisionProvider);
    await ref.read(almacenamientoProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final liberado = ref.watch(totalLiberadoProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Optimo'),
        actions: [
          IconButton(
            tooltip: 'Ajustes',
            icon: const Icon(Icons.settings_outlined),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AjustesPage())),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refrescar,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            if (ref.watch(actualizacionProvider).value?.disponible ?? false) ...[
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.system_update),
                  title: const Text('Hay una versión nueva de Optimo'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => buscarActualizaciones(context, ref),
                ),
              ),
              const SizedBox(height: 12),
            ],
            Entrada(
              indice: 0,
              child: Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  leading: const Icon(Icons.build_circle, size: 36),
                  title: const Text('Mantenimiento completo', style: TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: const Text('Analiza todo el teléfono y aplica lo recomendado'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const MantenimientoPage())),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Entrada(indice: 0, child: TarjetaRevision()),
            const SizedBox(height: 12),
            const Entrada(indice: 1, child: _TarjetaAlmacenamiento()),
            const SizedBox(height: 12),
            if (liberado > 0) ...[
              Entrada(
                indice: 1,
                child: Card(
                  color: Theme.of(context).colorScheme.secondaryContainer,
                  child: ListTile(
                    leading: const Icon(Icons.eco_outlined),
                    title: Text('Has liberado ${fmtBytes(liberado)} con Optimo'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => ref.read(pestanaProvider.notifier).ir(3),
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            const Entrada(indice: 2, child: _TarjetaBateria()),
            const SizedBox(height: 12),
            const Entrada(indice: 3, child: _TarjetaMemoria()),
            const SizedBox(height: 12),
            const Entrada(indice: 4, child: _TarjetaDispositivo()),
          ],
        ),
      ),
    );
  }
}

class _TarjetaAlmacenamiento extends ConsumerWidget {
  const _TarjetaAlmacenamiento();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final a = ref.watch(almacenamientoProvider);
    return Tarjeta(
      titulo: 'Almacenamiento',
      icono: Icons.sd_storage_outlined,
      child: switch (a) {
        AsyncData(:final value) => Column(
            children: [
              Row(children: [
                SizedBox(
                  width: 130,
                  height: 130,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: value.fraccionUsada),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, f, _) => Stack(alignment: Alignment.center, children: [
                      PieChart(PieChartData(
                        startDegreeOffset: -90,
                        sectionsSpace: 0,
                        centerSpaceRadius: 46,
                        sections: [
                          PieChartSectionData(value: f, color: colorUso(value.fraccionUsada), radius: 16, showTitle: false),
                          PieChartSectionData(
                            value: 1 - f,
                            color: t.colorScheme.surfaceContainerHighest,
                            radius: 16,
                            showTitle: false,
                          ),
                        ],
                      )),
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(fmtPct(f), style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                        Text('usado', style: t.textTheme.labelMedium),
                      ]),
                    ]),
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(fmtBytes(value.libre), style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                    Text('libres de ${fmtBytes(value.total)}', style: t.textTheme.bodyMedium),
                    const SizedBox(height: 8),
                    Text('${fmtBytes(value.usado)} en uso', style: t.textTheme.bodySmall),
                  ]),
                ),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CategoriasPage())),
                  icon: const Icon(Icons.donut_large),
                  label: const Text('Ver en qué se usa'),
                ),
              ),
            ],
          ),
        AsyncError() => const Text('No se pudo leer el almacenamiento.'),
        _ => const SizedBox(height: 130, child: Center(child: CircularProgressIndicator())),
      },
    );
  }
}

String textoSalud(SaludBateria s) => switch (s) {
      SaludBateria.buena => 'Buena',
      SaludBateria.sobrecalentada => 'Sobrecalentada',
      SaludBateria.muerta => 'Agotada',
      SaludBateria.sobrevoltaje => 'Sobrevoltaje',
      SaludBateria.fallo => 'Con fallas',
      SaludBateria.fria => 'Muy fría',
      SaludBateria.desconocida => 'Sin dato',
    };

String textoEstado(Bateria b) {
  final via = switch (b.conectado) {
    'ac' => ' (cargador)',
    'usb' => ' (USB)',
    'inalambrico' => ' (inalámbrica)',
    _ => '',
  };
  return switch (b.estado) {
    EstadoCarga.cargando => 'Cargando$via',
    EstadoCarga.completa => 'Carga completa',
    EstadoCarga.descargando => 'Sin cargar',
    EstadoCarga.sinCargar => 'Conectada, sin cargar',
    EstadoCarga.desconocido => 'Sin dato',
  };
}

class _TarjetaBateria extends ConsumerWidget {
  const _TarjetaBateria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final b = ref.watch(bateriaProvider);
    return Tarjeta(
      titulo: 'Batería',
      icono: Icons.battery_std_outlined,
      child: switch (b) {
        AsyncData(:final value) when value.nivel >= 0 => Column(
            children: [
              Row(children: [
                Icon(value.cargando ? Icons.battery_charging_full : Icons.battery_full,
                    size: 40, color: value.nivel <= 15 ? Paleta.coral : Paleta.menta),
                const SizedBox(width: 12),
                Text('${value.nivel} %', style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(width: 12),
                Expanded(child: Text(textoEstado(value), style: t.textTheme.bodyMedium)),
              ]),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: value.nivel / 100),
                  duration: const Duration(milliseconds: 800),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => LinearProgressIndicator(
                    value: v,
                    minHeight: 10,
                    color: value.nivel <= 15 ? Paleta.coral : Paleta.menta,
                    backgroundColor: t.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Dato('Temperatura', '${value.temperaturaC.toStringAsFixed(1).replaceAll('.', ',')} °C'),
              Dato('Salud', textoSalud(value.salud)),
              if (value.ciclos != null) Dato('Ciclos de carga', '${value.ciclos}'),
              if (value.voltajeMv != null && value.voltajeMv! > 0)
                Dato('Voltaje', '${(value.voltajeMv! / 1000).toStringAsFixed(2).replaceAll('.', ',')} V'),
              if (value.tecnologia != null && value.tecnologia!.isNotEmpty) Dato('Tecnología', value.tecnologia!),
            ],
          ),
        AsyncData() || AsyncError() => const Text('No se pudo leer la batería.'),
        _ => const LinearProgressIndicator(),
      },
    );
  }
}

class _TarjetaMemoria extends ConsumerWidget {
  const _TarjetaMemoria();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final m = ref.watch(memoriaProvider);
    return Tarjeta(
      titulo: 'Memoria RAM',
      icono: Icons.memory,
      child: switch (m) {
        AsyncData(:final value) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${fmtBytes(value.enUso)} en uso de ${fmtBytes(value.total)}', style: t.textTheme.bodyLarge),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: value.fraccionEnUso,
                  minHeight: 10,
                  color: t.colorScheme.primary,
                  backgroundColor: t.colorScheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Android administra la RAM por su cuenta y tenerla ocupada es normal. Cerrar las apps en segundo plano '
                'libera RAM un momento, pero Android las vuelve a abrir cuando las necesita: no hace el teléfono más rápido.',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 8),
              const _BotonCerrarApps(),
            ],
          ),
        AsyncError() => const Text('No se pudo leer la memoria.'),
        _ => const LinearProgressIndicator(),
      },
    );
  }
}

class _TarjetaDispositivo extends ConsumerWidget {
  const _TarjetaDispositivo();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final i = ref.watch(infoProvider);
    return Tarjeta(
      titulo: 'Tu dispositivo',
      icono: Icons.phone_android,
      child: switch (i) {
        AsyncData(:final value) => Column(children: [
            Dato('Modelo', '${value.fabricante} ${value.modelo}'.trim()),
            Dato('Android', '${value.android} (API ${value.sdk})'),
            Dato('Procesador', value.abi),
            Dato('Pantalla', value.pantalla),
          ]),
        AsyncError() => const Text('No se pudo leer la información del equipo.'),
        _ => const LinearProgressIndicator(),
      },
    );
  }
}

/// Cerrar apps en segundo plano con Shizuku, mostrando la RAM medida antes y después.
class _BotonCerrarApps extends ConsumerStatefulWidget {
  const _BotonCerrarApps();

  @override
  ConsumerState<_BotonCerrarApps> createState() => _BotonCerrarAppsState();
}

class _BotonCerrarAppsState extends ConsumerState<_BotonCerrarApps> {
  bool _trabajando = false;

  @override
  Widget build(BuildContext context) {
    final permitido = ref.watch(shizukuProvider).value?.permitido ?? false;
    if (!permitido) {
      return TextButton.icon(
        onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CachePage())),
        icon: const Icon(Icons.extension_outlined),
        label: const Text('Cerrar apps en segundo plano (requiere Shizuku)'),
      );
    }
    return OutlinedButton.icon(
      onPressed: _trabajando
          ? null
          : () async {
              setState(() => _trabajando = true);
              final (antes, despues, ok) = await cerrarSegundoPlano(ref);
              if (!mounted) return;
              setState(() => _trabajando = false);
              await showDialog<void>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(ok ? 'Apps en segundo plano cerradas' : 'No se pudo completar'),
                  content: Text(ok
                      ? 'RAM disponible: ${fmtBytes(antes)} → ${fmtBytes(despues)}.\n\n'
                          'Android volverá a abrir las apps que necesite, así que la RAM se ocupará de nuevo. '
                          'Esto no hace el teléfono más rápido; sirve si una app se quedó trabada.'
                      : 'Shizuku no pudo ejecutar el comando. Revisa que siga activo.'),
                  actions: [FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido'))],
                ),
              );
            },
      icon: _trabajando
          ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.layers_clear_outlined),
      label: const Text('Cerrar apps en segundo plano'),
    );
  }
}
