import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/rendimiento.dart';
import '../apps/cache_page.dart';
import '../comun/tarjeta.dart';
import '../guiado/consejo.dart';
import '../providers.dart';
import 'apps_rendimiento_page.dart';
import 'benchmark_page.dart';
import 'juegos_page.dart';

Color colorTermico(EstadoTermico e) => switch (e) {
      EstadoTermico.normal || EstadoTermico.leve => Paleta.menta,
      EstadoTermico.moderado => Paleta.ambar,
      EstadoTermico.desconocido => Paleta.pizarra,
      _ => Paleta.coral,
    };

/// Rendimiento: monitor en vivo, mediciones y lo que de verdad se puede optimizar en las apps.
class RendimientoPage extends ConsumerStatefulWidget {
  const RendimientoPage({super.key, this.intervalo = const Duration(seconds: 2)});
  final Duration intervalo;

  @override
  ConsumerState<RendimientoPage> createState() => _RendimientoPageState();
}

class _RendimientoPageState extends ConsumerState<RendimientoPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.intervalo, (_) => ref.invalidate(estadoRendimientoProvider));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final permitido = ref.watch(shizukuProvider).value?.permitido ?? false;
    final primario = t.colorScheme.primary;
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    Widget fila(IconData icono, String titulo, String texto, Widget pagina, {bool shizuku = false}) => ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icono, color: primario),
          title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
          subtitle: Text(shizuku && !permitido ? '$texto · necesita Shizuku' : texto,
              style: TextStyle(color: t.colorScheme.onSurfaceVariant)),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ir(shizuku && !permitido ? const CachePage() : pagina),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Rendimiento')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const ConsejoGuiado('Primero mide con el benchmark. Después de optimizar, vuelve a medir y compara.'),
          const _Monitor(),
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Jugar',
            icono: Icons.sports_esports_outlined,
            child: fila(Icons.play_circle_outline, 'Lanzador de juegos', 'No molestar, menos resolución y todo al máximo',
                const LanzadorJuegosPage(), shizuku: true),
          ),
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Medir',
            icono: Icons.speed,
            child: Column(children: [
              fila(Icons.timer_outlined, 'Benchmark', 'Procesador, memoria y almacenamiento, con historial', const BenchmarkPage()),
              fila(Icons.local_fire_department_outlined, 'Prueba de calentamiento', 'Cuánto rendimiento pierde con el calor',
                  const CalentamientoPage()),
            ]),
          ),
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Optimizar apps',
            icono: Icons.tune,
            child: Column(children: [
              fila(Icons.delete_sweep_outlined, 'Quitar apps preinstaladas', 'Debloat seguro y reversible', const DebloatPage(),
                  shizuku: true),
              fila(Icons.bedtime_outlined, 'Apps en segundo plano', 'Que no se despierten solas', const SegundoPlanoPage(),
                  shizuku: true),
              fila(Icons.rocket_launch_outlined, 'Compilar juegos al máximo', 'Abren y corren más fluido', const CompilarJuegosPage(),
                  shizuku: true),
            ]),
          ),
        ],
      ),
    );
  }
}

class _Monitor extends ConsumerWidget {
  const _Monitor();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final e = ref.watch(estadoRendimientoProvider).value;
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    if (e == null) return const Card(child: Padding(padding: EdgeInsets.all(24), child: LinearProgressIndicator()));
    final (nombre, texto) = textosTermico[e.termico]!;
    final color = colorTermico(e.termico);
    final activos = e.nucleos.where((n) => n.uso != null).toList();
    return Tarjeta(
      titulo: 'Ahora mismo',
      icono: Icons.monitor_heart_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.circle, size: 10, color: color),
          const SizedBox(width: 8),
          Text(nombre, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700, color: color)),
          const Spacer(),
          if (e.temperaturaBateria != null)
            Text('${e.temperaturaBateria!.toStringAsFixed(1).replaceAll('.', ',')} °C', style: t.textTheme.titleMedium),
        ]),
        const SizedBox(height: 2),
        Text(texto, style: secundario),
        if (e.presionTermica != null) ...[
          const SizedBox(height: 12),
          Dato('Presión por calor', '${(e.presionTermica!.clamp(0, 1) * 100).round()} %'),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: e.presionTermica!.clamp(0, 1).toDouble(),
              minHeight: 6,
              color: e.presionTermica! >= 0.85 ? Paleta.coral : (e.presionTermica! >= 0.6 ? Paleta.ambar : Paleta.menta),
              backgroundColor: t.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 4),
          Text('Al llegar a 100 %, Android empieza a bajar la velocidad para enfriarse.', style: secundario),
        ],
        if (e.nucleos.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('Núcleos: ${activos.length} de ${e.nucleos.length} activos', style: t.textTheme.titleSmall),
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final n in e.nucleos)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: Tooltip(
                      message: n.actualMhz == null ? 'Apagado' : '${n.actualMhz} de ${n.maxMhz} MHz',
                      child: Container(
                        height: 6 + 50 * (n.uso ?? 0),
                        decoration: BoxDecoration(
                          color: n.uso == null ? t.colorScheme.surfaceContainerHighest : t.colorScheme.primary.withValues(alpha: 0.35 + 0.65 * n.uso!),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          Text('Altura = velocidad de cada núcleo respecto de su máximo. Android los sube y baja solo según lo que haces.',
              style: secundario),
        ],
        if (e.encendidoDesde != null) ...[
          const SizedBox(height: 12),
          Dato('Encendido desde hace', fmtEncendido(e.encendidoDesde!)),
          if (convieneReiniciar(e.encendidoDesde))
            Text('Reinícialo: después de una semana encendido, reiniciar cierra procesos trabados y libera memoria de verdad.',
                style: t.textTheme.bodySmall?.copyWith(color: Paleta.ambar)),
        ],
      ]),
    );
  }
}
