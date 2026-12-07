import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/historial_bateria.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

final historialBateriaProvider = FutureProvider.autoDispose<List<MuestraBateria>>(
  (ref) async => leerHistorial(await ref.watch(servicioDispositivoProvider).historialBateria()),
);

String _coma(double x, [int d = 1]) => x.toStringAsFixed(d).replaceAll('.', ',');

/// Historial de batería: nivel, consumo y temperatura de los últimos días.
class HistorialBateriaPage extends ConsumerStatefulWidget {
  const HistorialBateriaPage({super.key});

  @override
  ConsumerState<HistorialBateriaPage> createState() => _HistorialBateriaPageState();
}

class _HistorialBateriaPageState extends ConsumerState<HistorialBateriaPage> {
  var _dias = 1;

  @override
  void initState() {
    super.initState();
    // Por si Android canceló el registro (por ejemplo, al forzar la detención de la app).
    if (ref.read(ajustesProvider).historialBateria) ref.read(servicioDispositivoProvider).activarHistorialBateria(true);
  }

  Future<void> _activar(bool si) async {
    if (!si) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('¿Apagar el historial?'),
          content: const Text('Se borra lo que se guardó hasta ahora.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Apagar')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await ref.read(servicioDispositivoProvider).activarHistorialBateria(si);
    await ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(historialBateria: si));
    ref.invalidate(historialBateriaProvider);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final activo = ref.watch(ajustesProvider.select((a) => a.historialBateria));
    final todas = ref.watch(historialBateriaProvider).value ?? const <MuestraBateria>[];
    final fin = todas.isEmpty ? DateTime.now() : todas.last.fecha;
    final muestras = desde(todas, fin.subtract(Duration(days: _dias)));
    final porHora = consumoPorHora(muestras);
    final dura = duracionCargaCompleta(porHora);
    final maxTemp = temperaturaMaxima(muestras);

    return Scaffold(
      appBar: AppBar(title: const Text('Historial de batería')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Card(
          child: Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              title: const Text('Registrar cada 15 minutos', style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('Nivel, temperatura y si está cargando. Se guarda 7 días, solo en tu teléfono.', style: secundario),
              value: activo,
              onChanged: _activar,
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!activo)
          Text('Actívalo para ver cuánto gasta tu batería por hora, cuánto dura una carga y si se calienta. '
              'Casi no consume: es una lectura rápida cada 15 minutos.', style: secundario)
        else if (muestras.length < 2)
          Text('Todavía no hay suficientes datos. Vuelve en una hora para ver la primera gráfica.', style: secundario)
        else ...[
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 1, label: Text('24 horas')),
                ButtonSegment(value: 3, label: Text('3 días')),
                ButtonSegment(value: 7, label: Text('7 días')),
              ],
              selected: {_dias},
              onSelectionChanged: (s) => setState(() => _dias = s.first),
            ),
          ),
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Nivel',
            icono: Icons.battery_std,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _Grafica(muestras: muestras, inicio: fin.subtract(Duration(days: _dias)), fin: fin),
              const SizedBox(height: 6),
              Row(children: [
                Expanded(child: Text(_dias == 1 ? 'Hace 24 h' : 'Hace $_dias días', style: secundario)),
                Expanded(child: Text('Última lectura', style: secundario, textAlign: TextAlign.end)),
              ]),
              const SizedBox(height: 4),
              Row(children: [
                Icon(Icons.circle, size: 8, color: Paleta.ambar),
                const SizedBox(width: 6),
                Flexible(child: Text('En amarillo: mientras cargaba', style: secundario)),
              ]),
            ]),
          ),
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Resumen',
            icono: Icons.insights_outlined,
            child: Column(children: [
              Dato('Gasto sin cargar', porHora == null ? 'Falta medir' : '${_coma(porHora)} % por hora'),
              Dato('Una carga completa dura', dura == null ? 'Falta medir' : 'unas ${dura.round()} horas'),
              Dato('Veces que cargaste', '${vecesCargado(muestras)}'),
              if (maxTemp != null) Dato('Temperatura máxima', '${_coma(maxTemp)} °C'),
            ]),
          ),
          const SizedBox(height: 12),
          if (porHora != null && porHora > 8)
            Text('Gasta bastante. Revisa qué apps consumen más en "Revisión paso a paso".', style: secundario),
          if (maxTemp != null && maxTemp >= 42)
            Text('Llegó a ${_coma(maxTemp)} °C: el calor desgasta la batería. Evita jugar mientras carga.', style: secundario),
          const SizedBox(height: 6),
          Text('Con el teléfono en reposo, Android puede tardar más en tomar una lectura: es normal ver huecos.', style: secundario),
        ],
      ]),
    );
  }
}

class _Grafica extends StatelessWidget {
  const _Grafica({required this.muestras, required this.inicio, required this.fin});
  final List<MuestraBateria> muestras;
  final DateTime inicio, fin;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    double x(DateTime f) => f.difference(inicio).inMinutes / 60;
    // Un hueco de más de 45 minutos corta la línea.
    List<FlSpot> puntos(bool Function(MuestraBateria a, MuestraBateria? anterior) incluir) {
      final r = <FlSpot>[];
      MuestraBateria? anterior;
      for (final m in muestras) {
        if (anterior != null && m.fecha.difference(anterior.fecha).inMinutes > 45) r.add(FlSpot.nullSpot);
        r.add(incluir(m, anterior) ? FlSpot(x(m.fecha), m.nivel.toDouble()) : FlSpot.nullSpot);
        anterior = m;
      }
      return r;
    }

    final secundario = t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return SizedBox(
      height: 170,
      child: LineChart(LineChartData(
        minY: 0,
        maxY: 100,
        minX: 0,
        maxX: x(fin),
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 50,
          getDrawingHorizontalLine: (_) => FlLine(color: t.colorScheme.outlineVariant, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: const AxisTitles(),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              interval: 50,
              reservedSize: MediaQuery.textScalerOf(context).scale(34),
              getTitlesWidget: (v, _) => Text('${v.round()}%', style: secundario),
            ),
          ),
        ),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: puntos((_, _) => true),
            color: t.colorScheme.primary,
            barWidth: 2.5,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: t.colorScheme.primary.withValues(alpha: 0.10)),
          ),
          LineChartBarData(
            // tramos cargando, encima de la línea principal
            spots: puntos((m, anterior) => m.cargando || (anterior?.cargando ?? false)),
            color: Paleta.ambar,
            barWidth: 3,
            dotData: const FlDotData(show: false),
          ),
        ],
      )),
    );
  }
}
