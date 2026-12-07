import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../ajustes/ajustes_page.dart';
import '../apps/cache_page.dart';
import '../comun/logo.dart';
import '../comun/tarjeta.dart';
import '../guiado/asistente_page.dart';
import '../bateria/bateria_page.dart';
import '../desarrollador/desarrollador_page.dart';
import '../guiado/consejo.dart';
import '../limpiar/categorias_page.dart';
import '../limpiar/duplicados_page.dart';
import '../mantenimiento/mantenimiento_notifier.dart';
import '../mantenimiento/mantenimiento_page.dart';
import '../novedades/novedades_page.dart';
import '../pantalla/pantalla_page.dart';
import '../providers.dart';
import '../rendimiento/rendimiento_page.dart';
import '../rendimiento/juegos_page.dart';
import '../revision/revision_page.dart';
import '../sistema/sistema_page.dart';
import '../soporte/soporte_page.dart';

void _ir(BuildContext context, Widget pagina) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => pagina));

/// Dashboard: salud del teléfono, indicadores rápidos, accesos directos y detalle por área.
///
/// Rendimiento: cada tarjeta escucha solo su propio dato (la batería y la RAM se releen cada
/// 20 s sin reconstruir el resto) y los gráficos van en su propia capa de dibujo.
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
    final guiado = ref.watch(ajustesProvider.select((a) => a.modoGuiado));
    final hayVersion = ref.watch(actualizacionProvider.select((a) => a.value?.disponible ?? false));
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refrescar,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              const _Encabezado(),
              const SizedBox(height: 14),
              const _TarjetaError(),
              const TarjetaPartida(),
              if (hayVersion) ...[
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
              if (guiado) ...[
                const Entrada(indice: 0, child: _TarjetaAsistente()),
                const SizedBox(height: 12),
              ],
              const Entrada(indice: 0, child: _Salud()),
              const SizedBox(height: 12),
              const Entrada(indice: 1, child: _Indicadores()),
              const SizedBox(height: 12),
              const Entrada(indice: 2, child: _Accesos()),
              const SizedBox(height: 16),
              const ConsejoGuiado('Desliza hacia abajo para actualizar los datos. Toca cualquier tarjeta para ver el detalle.'),
              const Entrada(indice: 3, child: _TarjetaAlmacenamiento()),
              const SizedBox(height: 12),
              const Entrada(indice: 4, child: _TarjetaHistorialMini()),
              const SizedBox(height: 12),
              const Entrada(indice: 5, child: _TarjetaBateria()),
              const SizedBox(height: 12),
              const Entrada(indice: 6, child: _TarjetaMemoria()),
              const SizedBox(height: 12),
              const Entrada(indice: 7, child: _TarjetaDispositivo()),
            ],
          ),
        ),
      ),
    );
  }
}

String _saludo(DateTime ahora) => ahora.hour < 12 ? 'Buenos días' : (ahora.hour < 19 ? 'Buenas tardes' : 'Buenas noches');

class _Encabezado extends StatelessWidget {
  const _Encabezado();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(children: [
      const LogoOptimo(tamano: 44),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Optimo', style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w900, letterSpacing: -0.3)),
          Text(_saludo(DateTime.now()), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ]),
      ),
      IconButton(tooltip: 'Soporte', icon: const Icon(Icons.support_agent), onPressed: () => _ir(context, const SoportePage())),
      IconButton(tooltip: 'Ajustes', icon: const Icon(Icons.settings_outlined), onPressed: () => _ir(context, const AjustesPage())),
    ]);
  }
}

/// Si Optimo se cerró por un error, lo dice y deja copiar el detalle para enviarlo a soporte.
class _TarjetaError extends ConsumerStatefulWidget {
  const _TarjetaError();

  @override
  ConsumerState<_TarjetaError> createState() => _TarjetaErrorState();
}

class _TarjetaErrorState extends ConsumerState<_TarjetaError> {
  var _oculta = false;

  @override
  Widget build(BuildContext context) {
    final error = ref.watch(ultimoErrorProvider).value;
    if (error == null || _oculta) return const SizedBox.shrink();
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tarjeta(
        titulo: 'Optimo se cerró por un error',
        icono: Icons.bug_report_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Perdón. Copia el detalle y envíalo a soporte para que lo arreglemos. No incluye datos personales.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: error));
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Detalle copiado.')));
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copiar detalle'),
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: () => setState(() => _oculta = true), child: const Text('Cerrar')),
          ]),
        ]),
      ),
    );
  }
}

class _TarjetaAsistente extends StatelessWidget {
  const _TarjetaAsistente();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      color: t.colorScheme.secondaryContainer,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _ir(context, const AsistentePage()),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Icon(Icons.assistant_navigation, size: 36, color: t.colorScheme.secondary),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('¿Qué quieres hacer hoy?', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const Text('Te guiamos paso a paso: liberar espacio, más fluidez, batería o ayuda.'),
              ]),
            ),
            const Icon(Icons.chevron_right),
          ]),
        ),
      ),
    );
  }
}

/// Puntuación de salud con anillo neón y botón de mantenimiento.
class _Salud extends ConsumerWidget {
  const _Salud();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final r = ref.watch(revisionProvider);
    final p = r.value?.puntuacion;
    final color = p == null ? t.colorScheme.primary : colorPuntuacion(p);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [t.colorScheme.primary.withValues(alpha: 0.12), t.colorScheme.secondary.withValues(alpha: 0.04)],
        ),
        border: Border.all(color: t.colorScheme.primary.withValues(alpha: 0.18)),
        boxShadow: brilloNeon(context, intensidad: 0.5),
      ),
      padding: const EdgeInsets.all(18),
      child: Column(children: [
        InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _ir(context, const RevisionPage()),
          child: Row(children: [
            RepaintBoundary(
              child: SizedBox(
                width: 96,
                height: 96,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: (p ?? 0) / 100),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => Stack(alignment: Alignment.center, children: [
                    SizedBox.expand(
                      child: CircularProgressIndicator(
                        value: p == null ? null : v,
                        strokeWidth: 8,
                        strokeCap: StrokeCap.round,
                        color: color,
                        backgroundColor: t.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                    Text(p == null ? '…' : '${(v * 100).round()}',
                        style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900, color: color)),
                  ]),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Revisión del teléfono', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(switch (r) {
                  AsyncData(:final value) when value.pendientes.isEmpty => 'Todo en orden.',
                  AsyncData(:final value) => value.pendientes.length == 1
                      ? '1 recomendación para que funcione mejor.'
                      : '${value.pendientes.length} recomendaciones para que funcione mejor.',
                  AsyncError() => 'Toca para revisar tu teléfono.',
                  _ => 'Revisando…',
                }),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => _ir(context, const MantenimientoPage()),
            icon: const Icon(Icons.build_circle),
            label: const Text('Mantenimiento completo'),
          ),
        ),
      ]),
    );
  }
}

/// Tres indicadores en una fila. Cada uno escucha solo su dato.
class _Indicadores extends ConsumerWidget {
  const _Indicadores();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alm = ref.watch(almacenamientoProvider).value;
    final mem = ref.watch(memoriaProvider).value;
    final bat = ref.watch(bateriaProvider).value;
    final items = [
      (Icons.sd_storage_outlined, 'Libre', alm == null ? '—' : fmtBytes(alm.libre),
          alm == null ? null : colorUso(alm.fraccionUsada)),
      (Icons.memory, 'RAM usada', mem == null ? '—' : fmtPct(mem.fraccionEnUso), null),
      (Icons.battery_std, 'Batería', bat == null || bat.nivel < 0 ? '—' : '${bat.nivel} %',
          bat == null ? null : (bat.nivel <= 15 ? Paleta.coral : Paleta.menta)),
    ];
    // Alto fijo (no proporcional al ancho) para que el texto quepa también en pantallas angostas.
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        mainAxisExtent: 96,
      ),
      children: [for (final (icono, etiqueta, valor, color) in items) _Indicador(icono, etiqueta, valor, color)],
    );
  }
}

class _Indicador extends StatelessWidget {
  const _Indicador(this.icono, this.etiqueta, this.valor, this.color);
  final IconData icono;
  final String etiqueta, valor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = color ?? t.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: t.colorScheme.outlineVariant),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Icon(icono, size: 20, color: c),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(valor, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(etiqueta, maxLines: 1, style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ),
      ]),
    );
  }
}

/// Accesos directos a lo más usado.
class _Accesos extends ConsumerWidget {
  const _Accesos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final items = <(IconData, String, VoidCallback)>[
      (Icons.cleaning_services, 'Limpiar', () => ref.read(pestanaProvider.notifier).ir(1)),
      (Icons.collections_outlined, 'Duplicadas', () => _ir(context, const DuplicadosPage())),
      (Icons.battery_charging_full, 'Batería', () => _ir(context, const BateriaPage())),
      (Icons.smartphone, 'Pantalla', () => _ir(context, const PantallaPage())),
      (Icons.sports_esports_outlined, 'Juego y red', () => _ir(context, const DesarrolladorPage())),
      (Icons.tune, 'Perfiles', () => _ir(context, const SistemaPage())),
      (Icons.speed, 'Rendimiento', () => _ir(context, const RendimientoPage())),
      (Icons.support_agent, 'Soporte', () => _ir(context, const SoportePage())),
    ];
    Widget fila(Iterable<(IconData, String, VoidCallback)> lista) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final (icono, texto, accion) in lista)
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: accion,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(color: t.colorScheme.primaryContainer, shape: BoxShape.circle),
                  child: Icon(icono, color: t.colorScheme.primary, size: 22),
                ),
                const SizedBox(height: 6),
                // una línea que se achica un poco si no cabe (sin cortar palabras)
                FittedBox(fit: BoxFit.scaleDown, child: Text(texto, style: t.textTheme.labelMedium, maxLines: 1)),
              ]),
            ),
          ),
        ),
    ]);
    return Column(children: [fila(items.take(4)), const SizedBox(height: 4), fila(items.skip(4))]);
  }
}

/// Espacio liberado en los últimos 6 meses (mini gráfico).
class _TarjetaHistorialMini extends ConsumerWidget {
  const _TarjetaHistorialMini();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final h = ref.watch(historialProvider);
    final total = ref.watch(totalLiberadoProvider);
    final ahora = DateTime.now();
    final meses = [for (var i = 5; i >= 0; i--) DateTime(ahora.year, ahora.month - i)];
    final valores = [
      for (final m in meses)
        h.where((r) => r.fecha.year == m.year && r.fecha.month == m.month).fold<int>(0, (s, r) => s + r.bytes).toDouble(),
    ];
    final maximo = valores.fold<double>(0, (a, b) => a > b ? a : b);
    return Tarjeta(
      titulo: 'Espacio liberado',
      icono: Icons.eco_outlined,
      alTocar: () => ref.read(pestanaProvider.notifier).ir(3),
      accion: Text(fmtBytes(total), style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800, color: t.colorScheme.primary)),
      child: total == 0
          ? const Text('Aún no liberas espacio con Optimo. Empieza por Limpiar o el mantenimiento completo.')
          : RepaintBoundary(
              child: SizedBox(
                height: 90,
                child: BarChart(
                  BarChartData(
                    maxY: maximo == 0 ? 1 : maximo * 1.2,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    barTouchData: const BarTouchData(enabled: false),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      topTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 18 * MediaQuery.textScalerOf(context).scale(1) + 4,
                          getTitlesWidget: (v, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(mesesEs[meses[v.toInt()].month - 1].substring(0, 3), style: t.textTheme.labelSmall),
                          ),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < valores.length; i++)
                        BarChartGroupData(x: i, barRods: [
                          BarChartRodData(
                            toY: valores[i],
                            width: 16,
                            color: i == valores.length - 1 ? t.colorScheme.primary : t.colorScheme.primary.withValues(alpha: 0.45),
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ]),
                    ],
                  ),
                ),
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
      alTocar: () => _ir(context, const BateriaPage()),
      accion: const Icon(Icons.chevron_right),
      child: switch (b) {
        AsyncData(:final value) when value.nivel >= 0 => Column(
            children: [
              Row(children: [
                Icon(value.cargando ? Icons.battery_charging_full : Icons.battery_full,
                    size: 32, color: value.nivel <= 15 ? Paleta.coral : Paleta.menta),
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
                    minHeight: 6,
                    color: value.nivel <= 15 ? Paleta.coral : Paleta.menta,
                    backgroundColor: t.colorScheme.surfaceContainerHighest,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Dato('Temperatura', '${value.temperaturaC.toStringAsFixed(1).replaceAll('.', ',')} °C'),
              Dato('Salud', textoSalud(value.salud)),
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
                  minHeight: 6,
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
