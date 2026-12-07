import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../comun/tarjeta.dart';
import '../guiado/consejo.dart';
import '../providers.dart';

const nombresOrigen = {
  OrigenLimpieza.archivosGrandes: 'Archivos grandes',
  OrigenLimpieza.duplicados: 'Fotos duplicadas',
  OrigenLimpieza.parecidas: 'Fotos parecidas',
  OrigenLimpieza.capturas: 'Capturas de pantalla',
  OrigenLimpieza.videosAntiguos: 'Videos antiguos',
  OrigenLimpieza.categorias: 'Categorías',
  OrigenLimpieza.apps: 'Apps desinstaladas',
  OrigenLimpieza.cache: 'Caché de apps',
  OrigenLimpieza.whatsapp: 'WhatsApp',
};

class HistorialPage extends ConsumerWidget {
  const HistorialPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final h = ref.watch(historialProvider);
    final total = ref.watch(totalLiberadoProvider);
    final ahora = DateTime.now();
    final meses = [for (var i = 5; i >= 0; i--) DateTime(ahora.year, ahora.month - i)];
    final porMes = [
      for (final m in meses)
        h.where((r) => r.fecha.year == m.year && r.fecha.month == m.month).fold<int>(0, (s, r) => s + r.bytes),
    ];
    final maximo = porMes.fold<int>(0, (a, b) => a > b ? a : b);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Historial'),
        actions: [
          if (h.isNotEmpty)
            IconButton(
              tooltip: 'Borrar historial',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('¿Borrar el historial?'),
                    content: const Text('Solo se borra este registro; no afecta a tus archivos.'),
                    actions: [
                      TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
                      FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
                    ],
                  ),
                );
                if (ok == true) await ref.read(historialProvider.notifier).borrarTodo();
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          const ConsejoGuiado('Aquí queda cada limpieza que haces con Optimo, con cuánto espacio liberaste.'),
          Tarjeta(
            titulo: 'Espacio liberado en total',
            icono: Icons.eco_outlined,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: total.toDouble()),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Text(fmtBytes(v),
                    style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: t.colorScheme.primary)),
              ),
              Text('${h.fold<int>(0, (s, r) => s + r.cantidad)} archivos en ${h.length} limpiezas'),
              const SizedBox(height: 16),
              SizedBox(
                height: 150,
                child: BarChart(
                  BarChartData(
                    maxY: maximo == 0 ? 1 : maximo * 1.2,
                    gridData: const FlGridData(show: false),
                    borderData: FlBorderData(show: false),
                    barTouchData: BarTouchData(
                      touchTooltipData: BarTouchTooltipData(
                        getTooltipColor: (_) => t.colorScheme.inverseSurface,
                        getTooltipItem: (g, _, r, _) => BarTooltipItem(
                          fmtBytes(r.toY),
                          TextStyle(color: t.colorScheme.onInverseSurface, fontSize: 12),
                        ),
                      ),
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      topTitles: const AxisTitles(),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 24,
                          getTitlesWidget: (v, meta) => SideTitleWidget(
                            meta: meta,
                            child: Text(mesesEs[meses[v.toInt()].month - 1].substring(0, 3),
                                style: t.textTheme.labelSmall),
                          ),
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var i = 0; i < meses.length; i++)
                        BarChartGroupData(x: i, barRods: [
                          BarChartRodData(
                            toY: porMes[i].toDouble(),
                            width: 22,
                            color: i == meses.length - 1 ? Paleta.menta : t.colorScheme.primary,
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ]),
                    ],
                  ),
                  duration: const Duration(milliseconds: 500),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (h.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('Aún no has borrado nada con Optimo. Aquí verás cada limpieza.', textAlign: TextAlign.center),
            )
          else
            for (final r in h)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: CircleAvatar(
                  backgroundColor: t.colorScheme.secondaryContainer,
                  child: Icon(Icons.check, color: t.colorScheme.onSecondaryContainer),
                ),
                title: Text(nombresOrigen[r.origen]!),
                subtitle: Text('${fmtFecha(r.fecha)} · ${r.cantidad} ${r.cantidad == 1 ? 'archivo' : 'archivos'}'),
                trailing: Text(fmtBytes(r.bytes), style: t.textTheme.titleSmall),
              ),
        ],
      ),
    );
  }
}
