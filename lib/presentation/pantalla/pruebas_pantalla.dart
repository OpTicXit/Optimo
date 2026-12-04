import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/pantalla.dart';
import '../../domain/servicios.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

/// Pantalla completa sin barras del sistema mientras dura una prueba.
mixin _PantallaCompleta<T extends StatefulWidget> on State<T> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }
}

class _BotonSalir extends StatelessWidget {
  const _BotonSalir();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Align(
      alignment: Alignment.topRight,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: IconButton.filledTonal(
          tooltip: 'Terminar prueba',
          onPressed: () => Navigator.maybePop(context),
          icon: const Icon(Icons.close),
        ),
      ),
    ),
  );
}

// --- Píxeles y manchas ---

class PruebaColoresPage extends StatefulWidget {
  const PruebaColoresPage({super.key});

  @override
  State<PruebaColoresPage> createState() => _PruebaColoresPageState();
}

class _PruebaColoresPageState extends State<PruebaColoresPage> with _PantallaCompleta {
  int _i = 0;
  bool _ayuda = true;

  @override
  Widget build(BuildContext context) {
    final (nombre, argb, pista) = coloresPrueba[_i];
    final fondo = Color(argb);
    final texto = fondo.computeLuminance() > 0.4 ? Colors.black : Colors.white;
    return Scaffold(
      backgroundColor: fondo,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() {
          _ayuda = false;
          _i = (_i + 1) % coloresPrueba.length;
        }),
        onLongPress: () => setState(() => _ayuda = !_ayuda),
        child: Stack(
          children: [
            if (_ayuda)
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$nombre (${_i + 1} de ${coloresPrueba.length})',
                        style: TextStyle(color: texto, fontSize: 22, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        pista,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: texto),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Toca para cambiar de color · Mantén presionado para ver esta ayuda',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: texto.withValues(alpha: 0.7), fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ),
            const _BotonSalir(),
          ],
        ),
      ),
    );
  }
}

// --- Prueba táctil (cuadrícula) ---

class PruebaTactilPage extends StatefulWidget {
  const PruebaTactilPage({super.key});

  @override
  State<PruebaTactilPage> createState() => _PruebaTactilPageState();
}

class _PruebaTactilPageState extends State<PruebaTactilPage> with _PantallaCompleta {
  CuadriculaTactil? _rejilla;
  final _ultimo = <int, Offset>{};
  bool _terminada = false;
  Size _tam = Size.zero;

  void _tocar(PointerEvent e) {
    final r = _rejilla;
    if (r == null || _terminada) return;
    final antes = _ultimo[e.pointer] ?? e.localPosition;
    r.marcarTrazo(antes.dx, antes.dy, e.localPosition.dx, e.localPosition.dy, _tam.width, _tam.height);
    _ultimo[e.pointer] = e.localPosition;
    setState(() {});
    if (r.completa) _terminar();
  }

  void _soltar(PointerEvent e) => _ultimo.remove(e.pointer);

  Future<void> _terminar() async {
    final r = _rejilla!;
    setState(() => _terminada = true);
    final faltan = r.faltantes.length;
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(faltan == 0 ? 'Toda la pantalla responde' : 'Quedaron $faltan zonas sin marcar'),
        content: Text(
          faltan == 0
              ? 'Marcaste el 100 % de la pantalla: el panel táctil funciona en todas partes.'
              : 'Las zonas sin marcar quedan en rojo. Si al repetir la prueba siempre fallan las mismas, es un fallo del panel táctil '
                    '(hardware) y necesita servicio técnico. Si cambian, probablemente no pasaste el dedo por ahí.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              setState(() {
                r.reiniciar();
                _terminada = false;
              });
            },
            child: const Text('Repetir'),
          ),
          FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Listo')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Paleta.fondo,
      body: LayoutBuilder(
        builder: (context, c) {
          _tam = c.biggest;
          _rejilla ??= CuadriculaTactil.para(c.maxWidth, c.maxHeight);
          final r = _rejilla!;
          return Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: _tocar,
            onPointerMove: _tocar,
            onPointerUp: _soltar,
            onPointerCancel: _soltar,
            child: Stack(
              children: [
                Positioned.fill(child: CustomPaint(painter: _PintorRejilla(r, _terminada, Theme.of(context).colorScheme.primary))),
                IgnorePointer(
                  child: SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          _terminada ? 'Prueba terminada' : 'Pasa el dedo por toda la pantalla · ${(r.cobertura * 100).floor()} %',
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: FilledButton.tonal(
                        onPressed: _terminada ? () => Navigator.maybePop(context) : _terminar,
                        child: Text(_terminada ? 'Salir' : 'Terminar'),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PintorRejilla extends CustomPainter {
  _PintorRejilla(this.r, this.terminada, this.color) : n = r.tocadas.length;
  final CuadriculaTactil r;
  final bool terminada;
  final Color color;
  final int n;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / r.columnas, h = size.height / r.filas;
    final lleno = Paint()..color = color.withValues(alpha: 0.75);
    final falta = Paint()..color = Paleta.coral.withValues(alpha: 0.8);
    final linea = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < r.total; i++) {
      final rect = Rect.fromLTWH((i % r.columnas) * w, (i ~/ r.columnas) * h, w, h);
      if (r.tocadas.contains(i)) {
        canvas.drawRect(rect, lleno);
      } else if (terminada) {
        canvas.drawRect(rect, falta);
      }
      canvas.drawRect(rect, linea);
    }
  }

  @override
  bool shouldRepaint(_PintorRejilla old) => old.n != n || old.terminada != terminada;
}

// --- Multitáctil ---

class PruebaMultitactilPage extends StatefulWidget {
  const PruebaMultitactilPage({super.key});

  @override
  State<PruebaMultitactilPage> createState() => _PruebaMultitactilPageState();
}

class _PruebaMultitactilPageState extends State<PruebaMultitactilPage> with _PantallaCompleta {
  final _dedos = <int, Offset>{};
  final _orden = <int, int>{};
  int _maximo = 0;

  static const _colores = [
    Color(0xFF00F5A0),
    Color(0xFF38BDF8),
    Color(0xFFFF2BD6),
    Color(0xFFA78BFA),
    Color(0xFFFFB020),
    Color(0xFFFF4D6D),
    Color(0xFF34D399),
    Color(0xFF60A5FA),
    Color(0xFFF472B6),
    Color(0xFFFACC15),
  ];

  void _mover(PointerEvent e) => setState(() {
    _orden.putIfAbsent(e.pointer, () => _orden.length);
    _dedos[e.pointer] = e.localPosition;
    if (_dedos.length > _maximo) _maximo = _dedos.length;
  });

  void _soltar(PointerEvent e) => setState(() {
    _dedos.remove(e.pointer);
    if (_dedos.isEmpty) _orden.clear();
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Paleta.fondo,
      body: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _mover,
        onPointerMove: _mover,
        onPointerUp: _soltar,
        onPointerCancel: _soltar,
        child: Stack(
          children: [
            for (final e in _dedos.entries)
              Positioned(
                left: e.value.dx - 44,
                top: e.value.dy - 44,
                child: IgnorePointer(
                  child: Container(
                    width: 88,
                    height: 88,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _colores[(_orden[e.key] ?? 0) % _colores.length].withValues(alpha: 0.3),
                      border: Border.all(color: _colores[(_orden[e.key] ?? 0) % _colores.length], width: 3),
                    ),
                    child: Text(
                      '${(_orden[e.key] ?? 0) + 1}',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ),
            IgnorePointer(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Dedos ahora: ${_dedos.length}', style: const TextStyle(color: Colors.white, fontSize: 20)),
                    Text(
                      'Máximo detectado: $_maximo',
                      style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 32),
                      child: Text(
                        'Apoya varios dedos a la vez. La mayoría de los teléfonos detecta 10; si algún dedo desaparece '
                        'al moverlo, esa zona puede estar fallando.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const _BotonSalir(),
          ],
        ),
      ),
    );
  }
}

// --- Frecuencia real ---

class PruebaFrecuenciaPage extends StatefulWidget {
  const PruebaFrecuenciaPage({super.key, this.declaradaHz});

  /// Lo que Android dice que debería dar la pantalla.
  final double? declaradaHz;

  @override
  State<PruebaFrecuenciaPage> createState() => _PruebaFrecuenciaPageState();
}

class _PruebaFrecuenciaPageState extends State<PruebaFrecuenciaPage> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  Duration _anterior = Duration.zero;
  final _intervalos = <Duration>[];
  double? _hz;
  double _x = 0;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick)..start();
  }

  void _tick(Duration t) {
    if (_anterior != Duration.zero) {
      _intervalos.add(t - _anterior);
      if (_intervalos.length > 240) _intervalos.removeAt(0);
    }
    _anterior = t;
    setState(() {
      _x = (t.inMicroseconds / 1e6 * 0.6) % 1;
      if (_intervalos.length % 30 == 0) _hz = hzMedidos(_intervalos);
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final hz = _hz;
    final declarada = widget.declaradaHz;
    final bajo = hz != null && declarada != null && declarada > 61 && hzRedondeados(hz) < declarada - 5;
    return Scaffold(
      appBar: AppBar(title: const Text('Frecuencia real')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              hz == null ? 'Midiendo…' : '${hzRedondeados(hz).toStringAsFixed(0)} Hz',
              textAlign: TextAlign.center,
              style: t.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            Text('cuadros por segundo que la pantalla está mostrando ahora', textAlign: TextAlign.center, style: t.textTheme.bodySmall),
            const SizedBox(height: 24),
            SizedBox(
              height: 60,
              child: LayoutBuilder(
                builder: (_, c) => Stack(
                  children: [
                    Positioned(
                      left: _x * (c.maxWidth - 40),
                      top: 0,
                      bottom: 0,
                      child: Container(
                        width: 40,
                        decoration: BoxDecoration(color: t.colorScheme.primary, borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            if (declarada != null) Text('Tu pantalla admite hasta ${declarada.round()} Hz.', textAlign: TextAlign.center),
            if (bajo) ...[
              const SizedBox(height: 12),
              Text(
                'Está funcionando por debajo de su máximo. Suele ser el ahorro de batería, la frecuencia en "estándar" o '
                '"automática" en Ajustes › Pantalla, o el teléfono caliente. En los juegos, además, cada juego decide su límite.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Paleta.ambar),
              ),
            ],
            const Spacer(),
            Text(
              'Mide los cuadros que Android le entrega a Optimo. Mueve el dedo por la pantalla si tu teléfono baja los Hz cuando no hay movimiento.',
              textAlign: TextAlign.center,
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

// --- Precisión del toque ---

/// Nueve objetivos repartidos por la pantalla: mide a cuántos milímetros cae cada toque.
class PruebaPrecisionPage extends StatefulWidget {
  const PruebaPrecisionPage({super.key, this.xdpi});
  final double? xdpi;

  @override
  State<PruebaPrecisionPage> createState() => _PruebaPrecisionPageState();
}

class _PruebaPrecisionPageState extends State<PruebaPrecisionPage> with _PantallaCompleta {
  final _toques = <(double, double)>[];
  ResultadoPrecision? _resultado;

  void _tocar(Offset p, Size area) {
    if (_resultado != null) return;
    setState(() {
      _toques.add((p.dx, p.dy));
      if (_toques.length == objetivosPrecision.length) {
        final objetivos = [for (final (x, y) in objetivosPrecision) (x * area.width, y * area.height)];
        _resultado = evaluarPrecision(
          objetivos,
          _toques,
          puntosPorMm: puntosPorMm(xdpi: widget.xdpi, pixelesPorPunto: MediaQuery.devicePixelRatioOf(context)),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final r = _resultado;
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          LayoutBuilder(
            builder: (context, c) {
              final area = Size(c.maxWidth, c.maxHeight);
              final i = _toques.length;
              return Listener(
                behavior: HitTestBehavior.opaque,
                onPointerDown: (e) => _tocar(e.localPosition, area),
                child: Stack(
                  children: [
                    if (r == null && i < objetivosPrecision.length)
                      Positioned(
                        left: objetivosPrecision[i].$1 * area.width - 24,
                        top: objetivosPrecision[i].$2 * area.height - 24,
                        child: const IgnorePointer(child: _Objetivo()),
                      ),
                    if (r == null)
                      Align(
                        alignment: const Alignment(0, 0.32),
                        child: IgnorePointer(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 40),
                            child: Text(
                              'Toca el centro de cada círculo con la yema del dedo (${i + 1} de 9)',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
          if (r != null)
            Center(
              child: Card(
                margin: const EdgeInsets.all(24),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        switch (r.veredicto) {
                          Precision.precisa => 'El toque es preciso',
                          Precision.aceptable => 'El toque es aceptable',
                          Precision.desviada => 'El toque está desviado',
                        },
                        style: t.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: switch (r.veredicto) {
                            Precision.precisa => Paleta.menta,
                            Precision.aceptable => Paleta.ambar,
                            Precision.desviada => Paleta.coral,
                          },
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text('Error promedio: ${r.promedioMm.toStringAsFixed(1).replaceAll('.', ',')} mm'),
                      Text('Zona menos precisa: ${nombresZona[r.peorZona]} (${r.peorMm.toStringAsFixed(1).replaceAll('.', ',')} mm)'),
                      const SizedBox(height: 10),
                      Text(switch (r.veredicto) {
                        Precision.precisa => 'Un dedo cubre unos 8 mm: con este error no vas a notar fallos.',
                        _ when r.corrida =>
                          'Los toques caen corridos siempre hacia el mismo lado. Suele ser el protector de pantalla o la funda: '
                              'quítalos y repite la prueba. Si sigue igual, el panel necesita servicio técnico.',
                        Precision.aceptable => 'Puede ser cómo tocaste. Repite la prueba con calma; si sale igual, revisa el protector.',
                        Precision.desviada =>
                          'Repite la prueba con calma. Si sale igual, limpia la pantalla, quita el protector y reinicia. '
                              'Android no permite recalibrar el táctil: si persiste, es un fallo del panel.',
                      }, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => setState(() {
                              _toques.clear();
                              _resultado = null;
                            }),
                            child: const Text('Repetir'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Listo')),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const _BotonSalir(),
        ],
      ),
    );
  }
}

class _Objetivo extends StatelessWidget {
  const _Objetivo();

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: 48,
      height: 48,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: c, width: 2),
        ),
        child: Center(
          child: Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
          ),
        ),
      ),
    );
  }
}

// --- Reparador de píxeles atascados ---

/// Cambia muy rápido entre colores puros sobre un píxel atascado. A veces lo destraba; no
/// repara píxeles muertos (negros) ni pantalla quemada.
class ReparadorPixelesPage extends ConsumerStatefulWidget {
  const ReparadorPixelesPage({super.key});

  @override
  ConsumerState<ReparadorPixelesPage> createState() => _ReparadorPixelesPageState();
}

class _ReparadorPixelesPageState extends ConsumerState<ReparadorPixelesPage> {
  bool _corriendo = false;
  bool _completa = false;
  int _minutos = 10;
  int _color = 0;
  Duration _resta = Duration.zero;
  Offset? _cuadro;
  Timer? _destello, _reloj;
  late final ServicioRevision _revision;

  @override
  void initState() {
    super.initState();
    _revision = ref.read(servicioRevisionProvider); // en dispose ya no se puede usar ref
  }

  void _iniciar() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _revision.mantenerPantallaEncendida(true);
    setState(() {
      _corriendo = true;
      _resta = Duration(minutes: _minutos);
    });
    _destello = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() => _color = (_color + 1) % coloresReparador.length);
    });
    _reloj = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => _resta -= const Duration(seconds: 1));
      if (_resta <= Duration.zero) _detener();
    });
  }

  void _detener() {
    _destello?.cancel();
    _reloj?.cancel();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _revision.mantenerPantallaEncendida(false);
    if (mounted) setState(() => _corriendo = false);
  }

  @override
  void dispose() {
    if (_corriendo) {
      _destello?.cancel();
      _reloj?.cancel();
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
      _revision.mantenerPantallaEncendida(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _corriendo ? _destellos() : _inicio(context);

  Widget _inicio(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Píxeles atascados')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Card(
            color: Paleta.coral.withValues(alpha: 0.12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.warning_amber_rounded, color: Paleta.coral),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tiene destellos rápidos de colores. No lo uses si tienes epilepsia fotosensible o te molestan las luces '
                      'intermitentes, y no mires la pantalla mientras corre.',
                      style: t.textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Qué hace',
            icono: Icons.auto_fix_high,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Un píxel atascado se ve siempre de un color (rojo, verde, azul o blanco). Cambiarlo muy rápido de color '
                  'durante unos minutos a veces lo destraba. No repara píxeles muertos (siempre negros), líneas ni pantalla quemada, '
                  'y no siempre funciona.',
                  style: secundario,
                ),
                const SizedBox(height: 16),
                Text('Dónde', style: t.textTheme.titleSmall),
                const SizedBox(height: 6),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Un cuadro')),
                    ButtonSegment(value: true, label: Text('Completa')),
                  ],
                  selected: {_completa},
                  onSelectionChanged: (s) => setState(() => _completa = s.first),
                ),
                const SizedBox(height: 6),
                Text(
                  _completa
                      ? 'Útil si no sabes dónde está el píxel.'
                      : 'Arrastra el cuadro encima del píxel: menos destellos para tus ojos.',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                Text('Durante', style: t.textTheme.titleSmall),
                const SizedBox(height: 6),
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 5, label: Text('5 min')),
                    ButtonSegment(value: 10, label: Text('10 min')),
                    ButtonSegment(value: 20, label: Text('20 min')),
                  ],
                  selected: {_minutos},
                  onSelectionChanged: (s) => setState(() => _minutos = s.first),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(onPressed: _iniciar, icon: const Icon(Icons.play_arrow), label: const Text('Empezar')),
                ),
                const SizedBox(height: 8),
                Text(
                  'Toca la pantalla dos veces para detenerlo. Si después de 2 o 3 intentos sigue igual, el píxel no tiene arreglo por software.',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _destellos() {
    final color = Color(coloresReparador[_color]);
    final m = _resta.inMinutes, s = _resta.inSeconds % 60;
    return Scaffold(
      backgroundColor: _completa ? color : Colors.black,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onDoubleTap: _detener,
        child: LayoutBuilder(
          builder: (context, c) {
            const lado = 96.0;
            final p = _cuadro ?? Offset(c.maxWidth / 2 - lado / 2, c.maxHeight / 2 - lado / 2);
            // a pantalla completa para que el doble toque funcione en cualquier parte
            return Stack(
              fit: StackFit.expand,
              children: [
                if (!_completa)
                  Positioned(
                    left: p.dx,
                    top: p.dy,
                    child: GestureDetector(
                      onPanUpdate: (d) => setState(() {
                        final n = p + d.delta;
                        _cuadro = Offset(n.dx.clamp(0, c.maxWidth - lado), n.dy.clamp(0, c.maxHeight - lado));
                      }),
                      child: Container(width: lado, height: lado, color: color),
                    ),
                  ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(999)),
                        child: Text(
                          '$m:${s.toString().padLeft(2, '0')} · doble toque para salir',
                          style: const TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
