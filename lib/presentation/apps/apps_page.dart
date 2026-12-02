import 'dart:typed_data';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../comun/tarjeta.dart';
import '../guiado/consejo.dart';
import '../providers.dart';

enum _Orden { tiempo, tamano }

/// Uso de apps: tiempo de pantalla y tamaño. Solo abre Ajustes; nunca desinstala.
class AppsPage extends ConsumerStatefulWidget {
  const AppsPage({super.key});

  @override
  ConsumerState<AppsPage> createState() => _AppsPageState();
}

class _AppsPageState extends ConsumerState<AppsPage> with WidgetsBindingObserver {
  PeriodoUso _periodo = PeriodoUso.hoy;
  _Orden _orden = _Orden.tiempo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Al volver de "Acceso a datos de uso" en Ajustes.
    if (s == AppLifecycleState.resumed) ref.invalidate(accesoUsoProvider);
  }

  @override
  Widget build(BuildContext context) {
    final acceso = ref.watch(accesoUsoProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Uso de apps')),
      body: switch (acceso) {
        AsyncData(value: true) => _lista(context),
        AsyncData(value: false) => const _ExplicacionAcceso(),
        AsyncError(:final error) => Center(child: Text('Error: $error')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Widget _lista(BuildContext context) {
    final t = Theme.of(context);
    final datos = ref.watch(usoAppsProvider(_periodo));
    return RefreshIndicator(
      onRefresh: () => ref.refresh(usoAppsProvider(_periodo).future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          const ConsejoGuiado('Toca una app para abrir su página en Ajustes: ahí puedes borrar su caché o desinstalarla.'),
          Row(children: [
            SegmentedButton<PeriodoUso>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: PeriodoUso.hoy, label: Text('Hoy')),
                ButtonSegment(value: PeriodoUso.semana, label: Text('7 días')),
              ],
              selected: {_periodo},
              onSelectionChanged: (s) => setState(() => _periodo = s.first),
            ),
            const Spacer(),
            PopupMenuButton<_Orden>(
              tooltip: 'Ordenar',
              icon: const Icon(Icons.sort),
              initialValue: _orden,
              onSelected: (o) => setState(() => _orden = o),
              itemBuilder: (_) => const [
                PopupMenuItem(value: _Orden.tiempo, child: Text('Por tiempo de uso')),
                PopupMenuItem(value: _Orden.tamano, child: Text('Por tamaño')),
              ],
            ),
          ]),
          const SizedBox(height: 12),
          ...switch (datos) {
            AsyncData(:final value) => () {
                final lista = [...value];
                if (_orden == _Orden.tiempo) {
                  lista.sort((a, b) => b.tiempoPrimerPlanoMs.compareTo(a.tiempoPrimerPlanoMs));
                } else {
                  lista.sort((a, b) => (b.bytesTotal ?? -1).compareTo(a.bytesTotal ?? -1));
                }
                final total = value.fold<int>(0, (s, a) => s + a.tiempoPrimerPlanoMs);
                return [
                  Tarjeta(
                    titulo: _periodo == PeriodoUso.hoy ? 'Tiempo de pantalla hoy' : 'Tiempo de pantalla (7 días)',
                    icono: Icons.timer_outlined,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(fmtDuracion(total), style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                      const SizedBox(height: 12),
                      _GraficoTop(value),
                      const SizedBox(height: 6),
                      Text('Cifras aproximadas que entrega Android.', style: t.textTheme.bodySmall),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  for (final a in lista)
                    ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: a.icono == null
                          ? const CircleAvatar(child: Icon(Icons.android))
                          : Image.memory(Uint8List.fromList(a.icono!), width: 40, height: 40),
                      title: Text(a.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                      subtitle: Text([
                        fmtDuracion(a.tiempoPrimerPlanoMs),
                        if (a.bytesTotal != null) fmtBytes(a.bytesTotal!),
                      ].join(' · ')),
                      trailing: const Icon(Icons.open_in_new, size: 18),
                      onTap: () => ref.read(servicioAppsProvider).abrirInfoApp(a.paquete),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Toca una app para abrir su página en Ajustes del sistema. Allí puedes borrar su caché, '
                    'sus datos o desinstalarla. Optimo nunca desinstala ni cierra apps por su cuenta.',
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
                ];
              }(),
            AsyncError(:final error) => [Text('No se pudo leer el uso: $error')],
            _ => [const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))],
          },
        ],
      ),
    );
  }
}

class _GraficoTop extends StatelessWidget {
  const _GraficoTop(this.apps);
  final List<UsoApp> apps;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final top = ([...apps]..sort((a, b) => b.tiempoPrimerPlanoMs.compareTo(a.tiempoPrimerPlanoMs)))
        .where((a) => a.tiempoPrimerPlanoMs > 0)
        .take(5)
        .toList();
    if (top.isEmpty) return const Text('Todavía no hay uso registrado en este periodo.');
    final maxMin = top.first.tiempoPrimerPlanoMs / 60000;
    return SizedBox(
      height: 160,
      child: BarChart(
        BarChartData(
          maxY: maxMin * 1.15,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (g, _, r, _) => BarTooltipItem(
                '${top[g.x].nombre}\n${fmtDuracion(top[g.x].tiempoPrimerPlanoMs)}',
                TextStyle(color: t.colorScheme.onInverseSurface, fontSize: 12),
              ),
              getTooltipColor: (_) => t.colorScheme.inverseSurface,
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                getTitlesWidget: (v, meta) {
                  final a = top[v.toInt()];
                  final n = a.nombre.length > 8 ? '${a.nombre.substring(0, 7)}…' : a.nombre;
                  return SideTitleWidget(meta: meta, child: Text(n, style: t.textTheme.labelSmall));
                },
              ),
            ),
          ),
          barGroups: [
            for (final (i, a) in top.indexed)
              BarChartGroupData(x: i, barRods: [
                BarChartRodData(
                  toY: a.tiempoPrimerPlanoMs / 60000,
                  width: 22,
                  color: i == 0 ? Paleta.menta : t.colorScheme.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
              ]),
          ],
        ),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      ),
    );
  }
}

class _ExplicacionAcceso extends ConsumerWidget {
  const _ExplicacionAcceso();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.query_stats, size: 72, color: t.colorScheme.primary),
        const SizedBox(height: 16),
        Text('Activa el acceso a datos de uso', textAlign: TextAlign.center, style: t.textTheme.titleLarge),
        const SizedBox(height: 16),
        const Text(
          'Para mostrarte cuánto tiempo usas cada app y cuánto espacio ocupa, Android exige que actives '
          '"Acceso a datos de uso" para Optimo en Ajustes del sistema.\n\n'
          '• Optimo solo lee esas cifras en tu teléfono; no las envía a ningún lado (no tiene internet).\n'
          '• Puedes desactivarlo cuando quieras en el mismo lugar.\n'
          '• Si no lo activas, el resto de Optimo funciona igual.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => ref.read(servicioAppsProvider).abrirAjustesAccesoUso(),
          icon: const Icon(Icons.settings),
          label: const Text('Abrir Ajustes'),
        ),
        const SizedBox(height: 8),
        Text('En la lista, busca "Optimo" y activa el permiso. Luego vuelve aquí.',
            textAlign: TextAlign.center, style: t.textTheme.bodySmall),
      ],
    );
  }
}
