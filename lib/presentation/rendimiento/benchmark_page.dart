import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/rendimiento.dart';
import '../../domain/servicios.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

String _dec(double v, [int d = 1]) => v.toStringAsFixed(d).replaceAll('.', ',');

String _fecha(DateTime f) => '${f.day}/${f.month} ${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';

/// Benchmark: procesador (un núcleo y todos), memoria y almacenamiento. Guarda el historial.
class BenchmarkPage extends ConsumerStatefulWidget {
  const BenchmarkPage({super.key, this.duracion = const Duration(seconds: 3)});
  final Duration duracion;

  @override
  ConsumerState<BenchmarkPage> createState() => _BenchmarkPageState();
}

class _BenchmarkPageState extends ConsumerState<BenchmarkPage> {
  static const _pasos = ['Procesador (1 núcleo)', 'Procesador (todos los núcleos)', 'Memoria', 'Almacenamiento'];
  int? _paso; // null = sin correr
  ResultadoBenchmark? _resultado;
  late final ServicioRevision _revision;

  @override
  void initState() {
    super.initState();
    _revision = ref.read(servicioRevisionProvider);
  }

  @override
  void dispose() {
    if (_paso != null) unawaited(_revision.mantenerPantallaEncendida(false));
    super.dispose();
  }

  Future<void> _correr() async {
    final b = ref.read(servicioBenchmarkProvider);
    final ms = widget.duracion.inMilliseconds;
    unawaited(_revision.mantenerPantallaEncendida(true));
    setState(() {
      _paso = 0;
      _resultado = null;
    });
    final uno = await b.cpuUnNucleo(widget.duracion);
    if (!mounted) return;
    setState(() => _paso = 1);
    final todos = await b.cpuMultinucleo(widget.duracion);
    if (!mounted) return;
    setState(() => _paso = 2);
    final memoria = await b.memoria(widget.duracion);
    if (!mounted) return;
    setState(() => _paso = 3);
    final alm = await b.almacenamiento();
    if (!mounted) return;
    final r = ResultadoBenchmark(
      fecha: DateTime.now(),
      cpuUnNucleo: puntosCpu(uno, ms),
      cpuMultinucleo: puntosCpu(todos, ms),
      memoriaGbs: memoria,
      escrituraMbs: alm?.$1,
      aleatoriaIops: alm?.$2,
    );
    unawaited(_revision.mantenerPantallaEncendida(false));
    await ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(benchmarks: agregarAlHistorial(a.benchmarks, r)));
    if (mounted) {
      setState(() {
        _paso = null;
        _resultado = r;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final historial = ref.watch(ajustesProvider.select((a) => a.benchmarks));
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final corriendo = _paso != null;
    final ultimo = _resultado ?? (historial.isEmpty ? null : historial.first);
    final anterior = ultimo == null ? null : historial.skipWhile((h) => h.fecha != ultimo.fecha).skip(1).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Benchmark')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (corriendo)
            Tarjeta(
              titulo: 'Midiendo…',
              icono: Icons.timer_outlined,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                for (final (i, p) in _pasos.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: i < _paso!
                            ? Icon(Icons.check, size: 20, color: t.colorScheme.primary)
                            : (i == _paso ? const CircularProgressIndicator(strokeWidth: 2) : null),
                      ),
                      const SizedBox(width: 10),
                      Text(p, style: i > _paso! ? secundario : null),
                    ]),
                  ),
                const SizedBox(height: 8),
                Text('No uses el teléfono mientras mide (unos 15 segundos).', style: secundario),
              ]),
            )
          else ...[
            if (ultimo != null) _Resultado(ultimo, anterior),
            if (ultimo != null) const SizedBox(height: 12),
            if (ultimo == null)
              Tarjeta(
                titulo: 'Cómo funciona',
                icono: Icons.info_outline,
                child: Text(
                  'Mide el procesador, la memoria y el almacenamiento en unos 15 segundos. Úsalo antes y después de optimizar: '
                  'así sabes si algo mejoró de verdad. Cierra las apps que estés usando y no lo midas mientras carga.',
                  style: secundario,
                ),
              ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _correr,
              icon: const Icon(Icons.play_arrow),
              label: Text(ultimo == null ? 'Medir' : 'Medir otra vez'),
            ),
          ],
          if (historial.length > 1) ...[
            const SizedBox(height: 16),
            Tarjeta(
              titulo: 'Historial',
              icono: Icons.history,
              child: Column(children: [
                for (final h in historial.take(6)) Dato(_fecha(h.fecha), '${h.cpuMultinucleo} pts · ${_dec(h.memoriaGbs)} GB/s'),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado(this.r, this.antes);
  final ResultadoBenchmark r;
  final ResultadoBenchmark? antes;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    String conCambio(String valor, num? ahora, num? previo) {
      final c = textoCambio(cambio(ahora, previo));
      return c.isEmpty ? valor : '$valor  ($c)';
    }

    return Tarjeta(
      titulo: 'Resultado',
      icono: Icons.insights,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${r.cpuMultinucleo}', style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: t.colorScheme.primary)),
        Text('puntos con todos los núcleos', style: secundario),
        const SizedBox(height: 12),
        Dato('Procesador, 1 núcleo', conCambio('${r.cpuUnNucleo} pts', r.cpuUnNucleo, antes?.cpuUnNucleo)),
        Dato('Procesador, todos', conCambio('${r.cpuMultinucleo} pts', r.cpuMultinucleo, antes?.cpuMultinucleo)),
        Dato('Memoria', conCambio('${_dec(r.memoriaGbs)} GB/s', r.memoriaGbs, antes?.memoriaGbs)),
        if (r.escrituraMbs != null) ...[
          Dato('Escritura', conCambio('${r.escrituraMbs!.round()} MB/s', r.escrituraMbs, antes?.escrituraMbs)),
          Dato('Escritura aleatoria', conCambio('${r.aleatoriaIops} op/s', r.aleatoriaIops, antes?.aleatoriaIops)),
          const SizedBox(height: 4),
          Text('Almacenamiento: ${textoAlmacenamiento(r.escrituraMbs!)}.', style: secundario),
        ] else
          Text('No se midió el almacenamiento: necesita al menos 1 GB libre.', style: secundario),
        const SizedBox(height: 8),
        Text(
          antes == null
              ? 'Vuelve a medir después de optimizar para comparar.'
              : 'Comparado con la medición anterior. Diferencias menores a 5 % son normales entre corridas.',
          style: secundario,
        ),
      ]),
    );
  }
}

/// Prueba de calentamiento: carga todos los núcleos varios minutos y mide cuánto rendimiento pierde.
class CalentamientoPage extends ConsumerStatefulWidget {
  const CalentamientoPage({super.key, this.ronda = const Duration(seconds: 10)});
  final Duration ronda;

  @override
  ConsumerState<CalentamientoPage> createState() => _CalentamientoPageState();
}

class _CalentamientoPageState extends ConsumerState<CalentamientoPage> {
  int _minutos = 5;
  bool _corriendo = false;
  bool _cancelar = false;
  final _rondas = <int>[];
  double? _tempInicio, _tempFin;
  late final ServicioRevision _revision;

  @override
  void initState() {
    super.initState();
    _revision = ref.read(servicioRevisionProvider);
  }

  @override
  void dispose() {
    _cancelar = true;
    if (_corriendo) unawaited(_revision.mantenerPantallaEncendida(false));
    super.dispose();
  }

  int get _total => (_minutos * 60 * 1000 / widget.ronda.inMilliseconds).round().clamp(4, 1000);

  Future<void> _correr() async {
    final b = ref.read(servicioBenchmarkProvider);
    final rend = ref.read(servicioRendimientoProvider);
    unawaited(_revision.mantenerPantallaEncendida(true));
    setState(() {
      _corriendo = true;
      _cancelar = false;
      _rondas.clear();
      _tempFin = null;
    });
    _tempInicio = (await rend.estado()).temperaturaBateria;
    for (var i = 0; i < _total && !_cancelar; i++) {
      final ops = await b.cpuMultinucleo(widget.ronda);
      if (!mounted || _cancelar) break;
      setState(() => _rondas.add(puntosCpu(ops, widget.ronda.inMilliseconds)));
    }
    if (!mounted) return;
    _tempFin = (await rend.estado()).temperaturaBateria;
    unawaited(_revision.mantenerPantallaEncendida(false));
    if (mounted) setState(() => _corriendo = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final s = _corriendo ? null : sostenido(_rondas);
    return Scaffold(
      appBar: AppBar(title: const Text('Prueba de calentamiento')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          if (!_corriendo && _rondas.isEmpty)
            Tarjeta(
              titulo: 'Cómo funciona',
              icono: Icons.info_outline,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(
                  'Pone a trabajar todos los núcleos al máximo durante varios minutos, como un juego exigente, y mide cuánto '
                  'baja la velocidad cuando se calienta. El teléfono se va a calentar: es normal y se enfría al terminar.',
                  style: secundario,
                ),
                const SizedBox(height: 12),
                Text('No lo hagas mientras carga ni con la batería por debajo de 20 %.', style: secundario),
                const SizedBox(height: 16),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 3, label: Text('3 min')),
                    ButtonSegment(value: 5, label: Text('5 min')),
                    ButtonSegment(value: 10, label: Text('10 min')),
                  ],
                  selected: {_minutos},
                  onSelectionChanged: (v) => setState(() => _minutos = v.first),
                ),
              ]),
            ),
          if (_rondas.isNotEmpty || _corriendo)
            Tarjeta(
              titulo: _corriendo ? 'Calentando… ${_rondas.length} de $_total' : 'Rendimiento por ronda',
              icono: Icons.show_chart,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (_corriendo)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: _rondas.length / _total, minHeight: 6),
                  ),
                const SizedBox(height: 12),
                if (_rondas.length >= 2) SizedBox(height: 160, child: _Grafica(_rondas)),
                if (_rondas.isNotEmpty) Text('Última ronda: ${_rondas.last} pts', style: secundario),
              ]),
            ),
          if (s != null) ...[
            const SizedBox(height: 12),
            _ResultadoCalor(s, _tempInicio, _tempFin),
          ],
          const SizedBox(height: 16),
          if (_corriendo)
            OutlinedButton.icon(
              onPressed: () => setState(() => _cancelar = true),
              icon: const Icon(Icons.stop),
              label: const Text('Detener'),
            )
          else
            FilledButton.icon(
              onPressed: _correr,
              icon: const Icon(Icons.play_arrow),
              label: Text(_rondas.isEmpty ? 'Empezar' : 'Repetir'),
            ),
        ],
      ),
    );
  }
}

class _Grafica extends StatelessWidget {
  const _Grafica(this.rondas);
  final List<int> rondas;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final maximo = rondas.reduce((a, b) => a > b ? a : b).toDouble();
    return RepaintBoundary(
      child: LineChart(LineChartData(
        minY: 0,
        maxY: maximo * 1.1,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: const FlTitlesData(show: false),
        lineTouchData: const LineTouchData(enabled: false),
        lineBarsData: [
          LineChartBarData(
            spots: [for (final (i, r) in rondas.indexed) FlSpot(i.toDouble(), r.toDouble())],
            isCurved: true,
            color: t.colorScheme.primary,
            barWidth: 3,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(show: true, color: t.colorScheme.primary.withValues(alpha: 0.12)),
          ),
        ],
      )),
    );
  }
}

class _ResultadoCalor extends StatelessWidget {
  const _ResultadoCalor(this.s, this.tempInicio, this.tempFin);
  final double s;
  final double? tempInicio, tempFin;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final v = veredictoCalor(s);
    final (titulo, texto) = textosCalor[v]!;
    final color = switch (v) {
      VeredictoCalor.mantiene => Paleta.menta,
      VeredictoCalor.bajaAlgo => Paleta.ambar,
      VeredictoCalor.bajaMucho => Paleta.coral,
    };
    return Tarjeta(
      titulo: 'Resultado',
      icono: Icons.local_fire_department_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${(s * 100).round().clamp(0, 100)} %',
            style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: color)),
        Text('del rendimiento inicial se mantiene con calor', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        Text(titulo, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        Text(texto, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        if (tempInicio != null && tempFin != null) ...[
          const SizedBox(height: 12),
          Dato('Temperatura de la batería', '${_dec(tempInicio!)} → ${_dec(tempFin!)} °C'),
        ],
      ]),
    );
  }
}
