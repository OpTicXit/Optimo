import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/pantalla.dart';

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
        child: Stack(children: [
          if (_ayuda)
            Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$nombre (${_i + 1} de ${coloresPrueba.length})',
                      style: TextStyle(color: texto, fontSize: 22, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 8),
                  Text(pista, textAlign: TextAlign.center, style: TextStyle(color: texto)),
                  const SizedBox(height: 16),
                  Text('Toca para cambiar de color · Mantén presionado para ver esta ayuda',
                      textAlign: TextAlign.center, style: TextStyle(color: texto.withValues(alpha: 0.7), fontSize: 12)),
                ]),
              ),
            ),
          const _BotonSalir(),
        ]),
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
        content: Text(faltan == 0
            ? 'Marcaste el 100 % de la pantalla: el panel táctil funciona en todas partes.'
            : 'Las zonas sin marcar quedan en rojo. Si al repetir la prueba siempre fallan las mismas, es un fallo del panel táctil '
                '(hardware) y necesita servicio técnico. Si cambian, probablemente no pasaste el dedo por ahí.'),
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
      body: LayoutBuilder(builder: (context, c) {
        _tam = c.biggest;
        _rejilla ??= CuadriculaTactil.para(c.maxWidth, c.maxHeight);
        final r = _rejilla!;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: _tocar,
          onPointerMove: _tocar,
          onPointerUp: _soltar,
          onPointerCancel: _soltar,
          child: Stack(children: [
            Positioned.fill(
              child: CustomPaint(painter: _PintorRejilla(r, _terminada, Theme.of(context).colorScheme.primary)),
            ),
            IgnorePointer(
              child: SafeArea(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      _terminada
                          ? 'Prueba terminada'
                          : 'Pasa el dedo por toda la pantalla · ${(r.cobertura * 100).floor()} %',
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
                  child: FilledButton.tonal(onPressed: _terminada ? () => Navigator.maybePop(context) : _terminar, child: Text(_terminada ? 'Salir' : 'Terminar')),
                ),
              ),
            ),
          ]),
        );
      }),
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
    Color(0xFF00F5A0), Color(0xFF38BDF8), Color(0xFFFF2BD6), Color(0xFFA78BFA), Color(0xFFFFB020),
    Color(0xFFFF4D6D), Color(0xFF34D399), Color(0xFF60A5FA), Color(0xFFF472B6), Color(0xFFFACC15),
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
        child: Stack(children: [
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
                  child: Text('${(_orden[e.key] ?? 0) + 1}',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          IgnorePointer(
            child: Center(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('Dedos ahora: ${_dedos.length}', style: const TextStyle(color: Colors.white, fontSize: 20)),
                Text('Máximo detectado: $_maximo',
                    style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 32),
                  child: Text('Apoya varios dedos a la vez. La mayoría de los teléfonos detecta 10; si algún dedo desaparece '
                      'al moverlo, esa zona puede estar fallando.',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white70)),
                ),
              ]),
            ),
          ),
          const _BotonSalir(),
        ]),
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(hz == null ? 'Midiendo…' : '${hzRedondeados(hz).toStringAsFixed(0)} Hz',
              textAlign: TextAlign.center, style: t.textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w800)),
          Text('cuadros por segundo que la pantalla está mostrando ahora', textAlign: TextAlign.center, style: t.textTheme.bodySmall),
          const SizedBox(height: 24),
          SizedBox(
            height: 60,
            child: LayoutBuilder(
              builder: (_, c) => Stack(children: [
                Positioned(
                  left: _x * (c.maxWidth - 40),
                  top: 0,
                  bottom: 0,
                  child: Container(width: 40, decoration: BoxDecoration(color: t.colorScheme.primary, borderRadius: BorderRadius.circular(8))),
                ),
              ]),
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
          Text('Mide los cuadros que Android le entrega a Optimo. Mueve el dedo por la pantalla si tu teléfono baja los Hz cuando no hay movimiento.',
              textAlign: TextAlign.center, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}
