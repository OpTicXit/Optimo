import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/bateria_salud.dart';
import '../../domain/servicios.dart';
import '../apps/apps_sin_uso_page.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

/// Mantenimiento a fondo de la batería: pasos guiados, medición y recalibrar el indicador.
class MantenimientoBateriaPage extends ConsumerStatefulWidget {
  const MantenimientoBateriaPage({super.key});

  @override
  ConsumerState<MantenimientoBateriaPage> createState() => _MantenimientoBateriaPageState();
}

class _MantenimientoBateriaPageState extends ConsumerState<MantenimientoBateriaPage> {
  final _hechos = <int>{};

  Future<void> _accion(AccionPaso a) async {
    final revision = ref.read(servicioRevisionProvider);
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    switch (a) {
      case AccionPaso.temperatura:
        ref.invalidate(bateriaProvider);
        final b = await ref.read(bateriaProvider.future);
        if (!mounted) return;
        final c = b.temperaturaC;
        await showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: Text('${c.toStringAsFixed(1).replaceAll('.', ',')} °C'),
            content: Text(c < 37
                ? 'Temperatura normal.'
                : (b.cargando
                    ? 'Está tibia porque está cargando. Si pasa de 42 °C, desconéctala un rato.'
                    : 'Está tibia. Si no la estás usando, alguna app trabaja de fondo: revisa el uso de batería.')),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido'))],
          ),
        );
      case AccionPaso.usoBateria:
        await revision.abrirAjuste(AjusteSistema.usoBateria);
      case AccionPaso.ahorro:
        await revision.abrirAjuste(AjusteSistema.usoBateria);
      case AccionPaso.appsSinUso:
        ir(const AppsSinUsoPage());
      case AccionPaso.actualizacion:
        await revision.abrirAjuste(AjusteSistema.actualizacion);
      case AccionPaso.medir:
        ir(const MedicionBateriaPage());
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hechos = _hechos.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Batería a fondo')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text('$hechos de ${pasosBateria.length} pasos', style: t.textTheme.titleSmall),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: hechos / pasosBateria.length,
              minHeight: 6,
              backgroundColor: t.colorScheme.surfaceContainerHighest,
            ),
          ),
          const SizedBox(height: 16),
          for (final (i, p) in pasosBateria.indexed)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 16, 8),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Checkbox(
                    value: _hechos.contains(i),
                    onChanged: (v) => setState(() => v == true ? _hechos.add(i) : _hechos.remove(i)),
                  ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const SizedBox(height: 10),
                      Text(p.titulo, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 4),
                      Text(p.texto, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          style: TextButton.styleFrom(padding: EdgeInsets.zero),
                          onPressed: () async {
                            await _accion(p.accion);
                            if (mounted) setState(() => _hechos.add(i));
                          },
                          child: Text(p.boton),
                        ),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          const SizedBox(height: 6),
          const _Recalibrar(),
        ],
      ),
    );
  }
}

class _Recalibrar extends StatelessWidget {
  const _Recalibrar();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return Tarjeta(
      titulo: 'Recalibrar el indicador del %',
      icono: Icons.tune,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Solo si el porcentaje salta: se apaga con 10-20 %, o pasa de 30 % a 5 % de golpe. '
          'Esto corrige la lectura del porcentaje, no repara la batería. Hazlo como mucho una vez cada pocos meses.',
          style: secundario,
        ),
        const SizedBox(height: 12),
        for (final (i, paso) in pasosRecalibrar.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 11, child: Text('${i + 1}', style: t.textTheme.labelSmall)),
              const SizedBox(width: 10),
              Expanded(child: Text(paso)),
            ]),
          ),
      ]),
    );
  }
}

enum _Fase { lista, midiendo, hecha }

/// Mide la corriente durante un minuto: con el cargador conectado dice qué tan rápido carga; sin
/// cargador, cuánto consume y cuánto duraría.
class MedicionBateriaPage extends ConsumerStatefulWidget {
  const MedicionBateriaPage({super.key, this.duracion = const Duration(seconds: 60), this.intervalo = const Duration(seconds: 2)});
  final Duration duracion, intervalo;

  @override
  ConsumerState<MedicionBateriaPage> createState() => _MedicionBateriaPageState();
}

class _MedicionBateriaPageState extends ConsumerState<MedicionBateriaPage> {
  _Fase _fase = _Fase.lista;
  Timer? _timer;
  final _muestras = <int?>[];
  DetalleBateria? _ultimo;
  bool _cargandoAlInicio = false;
  bool _cambioEstado = false;
  int _transcurrido = 0;
  late final ServicioRevision _revision;

  @override
  void initState() {
    super.initState();
    _revision = ref.read(servicioRevisionProvider); // en dispose ya no se puede usar ref
  }

  int get _total => widget.duracion.inMilliseconds ~/ widget.intervalo.inMilliseconds;

  Future<void> _iniciar() async {
    final servicio = ref.read(servicioDispositivoProvider);
    final primero = await servicio.bateriaDetalle();
    if (!mounted) return;
    unawaited(_revision.mantenerPantallaEncendida(true));
    setState(() {
      _fase = _Fase.midiendo;
      _muestras
        ..clear()
        ..add(primero.corrienteMa);
      _ultimo = primero;
      _cargandoAlInicio = primero.bateria.cargando;
      _cambioEstado = false;
      _transcurrido = 1;
    });
    _timer = Timer.periodic(widget.intervalo, (_) async {
      final d = await servicio.bateriaDetalle();
      if (!mounted || _fase != _Fase.midiendo) return;
      setState(() {
        _ultimo = d;
        if (d.bateria.cargando != _cargandoAlInicio) _cambioEstado = true;
        _muestras.add(d.corrienteMa);
        _transcurrido++;
        if (_transcurrido >= _total || _cambioEstado) _terminar();
      });
    });
  }

  void _terminar() {
    _timer?.cancel();
    _fase = _Fase.hecha;
    unawaited(_revision.mantenerPantallaEncendida(false));
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_fase == _Fase.midiendo) unawaited(_revision.mantenerPantallaEncendida(false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Medir carga y consumo')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          switch (_fase) {
            _Fase.lista => Tarjeta(
                titulo: 'Cómo funciona',
                icono: Icons.info_outline,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Mide la corriente de la batería durante ${widget.duracion.inSeconds} segundos.', style: secundario),
                  const SizedBox(height: 10),
                  const Text('• Con el cargador conectado: qué tan rápido carga (revisa el cable y el cargador).'),
                  const SizedBox(height: 4),
                  const Text('• Sin cargador: cuánto consume con uso ligero y cuánto duraría.'),
                  const SizedBox(height: 10),
                  Text('No uses el teléfono mientras mide. Para medir el cargador, que la batería esté por debajo de 80 %.',
                      style: secundario),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(onPressed: _iniciar, icon: const Icon(Icons.play_arrow), label: const Text('Empezar')),
                  ),
                ]),
              ),
            _Fase.midiendo => Tarjeta(
                titulo: _cargandoAlInicio ? 'Midiendo la carga…' : 'Midiendo el consumo…',
                icono: Icons.timer_outlined,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(value: _transcurrido / _total, minHeight: 6),
                  ),
                  const SizedBox(height: 12),
                  if (_ultimo?.corrienteMa != null) Dato('Ahora', '≈ ${_ultimo!.corrienteMa} mA'),
                  Text('No toques el teléfono hasta que termine.', style: secundario),
                ]),
              ),
            _Fase.hecha => _Resultado(
                medianaMa: medianaCorriente(_muestras),
                cargando: _cargandoAlInicio,
                cambioEstado: _cambioEstado,
                detalle: _ultimo,
                otraVez: () => setState(() => _fase = _Fase.lista),
              ),
          },
        ],
      ),
    );
  }
}

class _Resultado extends StatelessWidget {
  const _Resultado({required this.medianaMa, required this.cargando, required this.cambioEstado, required this.detalle, required this.otraVez});
  final int? medianaMa;
  final bool cargando, cambioEstado;
  final DetalleBateria? detalle;
  final VoidCallback otraVez;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final boton = SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(onPressed: otraVez, icon: const Icon(Icons.refresh), label: const Text('Medir otra vez')),
    );
    if (cambioEstado) {
      return Tarjeta(
        titulo: 'Se interrumpió',
        icono: Icons.power_off_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('El cargador se conectó o desconectó durante la medición. Vuelve a intentarlo sin moverlo.', style: secundario),
          const SizedBox(height: 12),
          boton,
        ]),
      );
    }
    final ma = medianaMa;
    if (ma == null || detalle == null) {
      return Tarjeta(
        titulo: 'Sin datos',
        icono: Icons.help_outline,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Tu teléfono no informa la corriente de la batería, así que no se puede medir.', style: secundario),
          const SizedBox(height: 12),
          boton,
        ]),
      );
    }
    final d = detalle!;
    final nivel = d.bateria.nivel;
    if (cargando) {
      final v = velocidadCarga(ma);
      final (titulo, texto) = textosVelocidad[v]!;
      final llena = horasParaLlenar(capacidadMah: d.capacidadEstimadaMah ?? d.capacidadDisenoMah, nivel: nivel, cargaMa: ma);
      final color = switch (v) { VelocidadCarga.lenta => Paleta.ambar, _ => Paleta.menta };
      return Tarjeta(
        titulo: 'Resultado',
        icono: Icons.bolt,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(titulo, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: color)),
          const SizedBox(height: 4),
          Text(texto, style: secundario),
          const SizedBox(height: 12),
          Dato('Corriente de carga', '≈ $ma mA'),
          if (llena != null) Dato('Llena en', '≈ ${fmtHoras(llena)}'),
          if (nivel >= 80) ...[
            const SizedBox(height: 6),
            Text('Sobre 80 % el teléfono carga más lento a propósito para cuidar la batería: el resultado sale más bajo.',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ],
          const SizedBox(height: 12),
          boton,
        ]),
      );
    }
    final carga = d.cargaActualMah ?? (d.capacidadDisenoMah == null ? null : d.capacidadDisenoMah! * nivel ~/ 100);
    final horas = horasRestantes(cargaMah: carga, consumoMa: ma);
    return Tarjeta(
      titulo: 'Resultado',
      icono: Icons.battery_std,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (horas != null)
          Text('≈ ${fmtHoras(horas)}', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800, color: Paleta.menta)),
        if (horas != null) Text('de uso ligero con la carga que le queda ($nivel %).', style: secundario),
        const SizedBox(height: 12),
        Dato('Consumo', '≈ $ma mA'),
        const SizedBox(height: 6),
        Text('Medido con la pantalla encendida y sin hacer nada más. Con juegos, cámara o datos móviles dura menos.',
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 12),
        boton,
      ]),
    );
  }
}
