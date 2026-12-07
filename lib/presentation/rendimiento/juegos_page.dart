import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/ajustes.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/juego.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';
import '../sistema/ajustes_sistema.dart';
import 'apps_rendimiento_page.dart';

final resolucionProvider = FutureProvider.autoDispose<ResolucionPantalla?>((ref) => ref.watch(servicioRendimientoProvider).leerResolucion());

/// Prepara el teléfono, abre el juego y guarda lo que había para dejarlo igual al terminar.
/// La sesión se guarda antes de cada cambio: si algo falla a la mitad, "Terminé de jugar" igual restaura.
Future<void> iniciarPartida(WidgetRef ref, UsoApp juego) async {
  final srv = ref.read(servicioRendimientoProvider);
  final cache = ref.read(servicioCacheProvider);
  final notifier = ref.read(ajustesProvider.notifier);
  final a = ref.read(ajustesProvider);
  var sesion = SesionJuego(paquete: juego.paquete, nombre: juego.nombre, inicio: DateTime.now());
  Future<void> guardar(SesionJuego s) async {
    sesion = s;
    await notifier.cambiar((x) => x.copyWith(sesionJuego: s));
  }

  await guardar(sesion);
  final hw = await ref.read(servicioDispositivoProvider).hardware();
  final cambios = cambiosParaJugar(refrescoMaxHz: hw.refrescoMaxHz > 0 ? hw.refrescoMaxHz : 60);

  await asegurarOriginales(ref);
  final leidos = await cache.leerAjustes([for (final c in cambios) c.clave]) ?? const {};
  for (final c in cambios) {
    await guardar(sesion.con(ajustesAntes: {...sesion.ajustesAntes, c.clave: leidos[c.clave]}));
    await cache.escribirAjuste(c.clave, c.valor);
  }

  if (a.noMolestarJuego) {
    final zen = await srv.leerNoMolestar();
    await guardar(sesion.con(noMolestarAntes: modoNoMolestar(zen)));
    await srv.noMolestar('priority');
  }

  if (a.resolucionJuego < 1) {
    final r = await srv.leerResolucion();
    if (r != null) {
      final (w, h, d) = resolucionReducida(r, a.resolucionJuego);
      await guardar(sesion.con(tamanoAntes: r.tamanoParaRestaurar, densidadAntes: r.densidadParaRestaurar));
      await srv.fijarResolucion('${w}x$h', '$d');
    }
  }

  if (!a.modosJuego.containsKey(juego.paquete)) {
    await guardar(sesion.con(modoJuegoAntes: 'standard'));
    await cache.modoJuego(juego.paquete, 'performance');
  }
  await srv.abrirApp(juego.paquete);
}

/// Deja todo como estaba antes de la partida.
Future<void> terminarPartida(WidgetRef ref) async {
  final s = ref.read(ajustesProvider).sesionJuego;
  if (s == null) return;
  final srv = ref.read(servicioRendimientoProvider);
  final cache = ref.read(servicioCacheProvider);
  for (final e in s.ajustesAntes.entries) {
    await cache.escribirAjuste(e.key, e.value);
  }
  if (s.noMolestarAntes != null) await srv.noMolestar(s.noMolestarAntes!);
  if (s.tamanoAntes != null) await srv.fijarResolucion(s.tamanoAntes!, s.densidadAntes ?? 'reset');
  if (s.modoJuegoAntes != null) await cache.modoJuego(s.paquete, s.modoJuegoAntes!);
  await ref.read(ajustesProvider.notifier).cambiar((x) => x.copyWith(borrarSesion: true));
  ref
    ..invalidate(valoresSistemaProvider)
    ..invalidate(estadoSistemaProvider)
    ..invalidate(resolucionProvider);
}

/// Aviso de partida en curso con el botón para dejar todo como estaba.
class TarjetaPartida extends ConsumerStatefulWidget {
  const TarjetaPartida({super.key});

  @override
  ConsumerState<TarjetaPartida> createState() => _TarjetaPartidaState();
}

class _TarjetaPartidaState extends ConsumerState<TarjetaPartida> {
  var _ocupado = false;

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(ajustesProvider.select((a) => a.sesionJuego));
    if (s == null) return const SizedBox.shrink();
    final t = Theme.of(context);
    final hora = '${s.inicio.hour}:${s.inicio.minute.toString().padLeft(2, '0')}';
    final cambios = [
      if (s.ajustesAntes.isNotEmpty) 'pantalla y batería',
      if (s.noMolestarAntes != null) 'No molestar',
      if (s.tamanoAntes != null) 'resolución',
      if (s.modoJuegoAntes != null) 'modo de juego',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tarjeta(
        titulo: 'Jugando: ${s.nombre}',
        icono: Icons.sports_esports,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
            cambios.isEmpty ? 'Desde las $hora.' : 'Desde las $hora. Cambiado: ${cambios.join(', ')}.',
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                onPressed: _ocupado
                    ? null
                    : () async {
                        setState(() => _ocupado = true);
                        await terminarPartida(ref);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                            .showSnackBar(const SnackBar(content: Text('Listo: todo quedó como estaba antes de jugar.')));
                      },
                icon: const Icon(Icons.restore),
                label: const Text('Terminé de jugar'),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: 'Volver al juego',
              onPressed: () => ref.read(servicioRendimientoProvider).abrirApp(s.paquete),
              icon: const Icon(Icons.play_arrow),
            ),
          ]),
        ]),
      ),
    );
  }
}

/// Lanzador de juegos: No molestar, resolución más baja, pantalla al máximo y modo de juego.
class LanzadorJuegosPage extends ConsumerStatefulWidget {
  const LanzadorJuegosPage({super.key, this.prueba = const Duration(seconds: 10)});
  final Duration prueba;

  @override
  ConsumerState<LanzadorJuegosPage> createState() => _LanzadorJuegosPageState();
}

class _LanzadorJuegosPageState extends ConsumerState<LanzadorJuegosPage> {
  String? _abriendo;

  Future<void> _jugar(UsoApp juego) async {
    setState(() => _abriendo = juego.paquete);
    await iniciarPartida(ref, juego);
    if (mounted) setState(() => _abriendo = null);
  }

  Future<void> _probar(ResolucionPantalla r, double factor) async {
    final (w, h, d) = resolucionReducida(r, factor);
    final srv = ref.read(servicioRendimientoProvider);
    if (!await srv.fijarResolucion('${w}x$h', '$d')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tu teléfono no permitió cambiar la resolución.')));
      }
      return;
    }
    if (mounted) {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _DialogoPrueba(duracion: widget.prueba, texto: '$w × $h'),
      );
    }
    await srv.fijarResolucion(r.tamanoParaRestaurar, r.densidadParaRestaurar);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final a = ref.watch(ajustesProvider);
    final listas = ref.watch(listasPaquetesProvider);
    final juegos = ref.watch(juegosProvider);
    final resolucion = ref.watch(resolucionProvider).value;
    void cambiar(Ajustes Function(Ajustes) f) => ref.read(ajustesProvider.notifier).cambiar(f);

    return Scaffold(
      appBar: AppBar(title: const Text('Lanzador de juegos')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text('Abre tus juegos desde aquí: Optimo prepara el teléfono y, al terminar, deja todo como estaba.', style: secundario),
        const SizedBox(height: 12),
        const TarjetaPartida(),
        if (listas case AsyncData(value: null))
          const SinShizuku()
        else ...[
          if (resolucion != null && a.sesionJuego == null && (resolucion.anchoActual != null || resolucion.densidadActual != null))
            _AvisoResolucion(resolucion),
          Tarjeta(
            titulo: 'Al jugar',
            icono: Icons.tune,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Material(
                type: MaterialType.transparency,
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('No molestar'),
                  subtitle: Text('Solo pasan alarmas y llamadas de tus favoritos', style: secundario),
                  value: a.noMolestarJuego,
                  onChanged: (v) => cambiar((x) => x.copyWith(noMolestarJuego: v)),
                ),
              ),
              const SizedBox(height: 8),
              Text('Resolución', style: t.textTheme.titleSmall),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<double>(
                  showSelectedIcon: false,
                  segments: [
                    for (final f in factoresResolucion)
                      ButtonSegment(value: f, label: FittedBox(child: Text(nombreResolucion(f)))),
                  ],
                  selected: {a.resolucionJuego},
                  onSelectionChanged: (s) => cambiar((x) => x.copyWith(resolucionJuego: s.first)),
                ),
              ),
              const SizedBox(height: 8),
              if (resolucion != null && a.resolucionJuego < 1) ...[
                Builder(builder: (_) {
                  final (w, h, _) = resolucionReducida(resolucion, a.resolucionJuego);
                  final menos = (ahorroPixeles(a.resolucionJuego) * 100).round();
                  return Text('${resolucion.ancho} × ${resolucion.alto} → $w × $h · la GPU dibuja $menos % menos píxeles',
                      style: secundario);
                }),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8), alignment: Alignment.centerLeft),
                    onPressed: () => _probar(resolucion, a.resolucionJuego),
                    icon: const Icon(Icons.visibility_outlined),
                    label: Text('Probar ${widget.prueba.inSeconds} segundos'),
                  ),
                ),
              ] else
                Text('Menos resolución = más FPS y menos calor en juegos que van lentos. Todo se ve del mismo tamaño, '
                    'solo un poco menos nítido.', style: secundario),
              const SizedBox(height: 8),
              Text('Siempre: pantalla a su frecuencia máxima, sin ahorro de batería y modo de juego en rendimiento (Android 12+).',
                  style: secundario),
            ]),
          ),
          const SizedBox(height: 12),
          Text('Tus juegos', style: t.textTheme.titleMedium),
          switch (juegos) {
            AsyncData(value: final l) when l.isEmpty => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text('No encontramos juegos instalados.', style: secundario),
              ),
            AsyncData(value: final l) => Column(children: [
                for (final j in l)
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ListTile(
                      leading: IconoApp(j),
                      title: Text(j.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                      trailing: _abriendo == j.paquete
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : FilledButton.tonal(
                              onPressed: _abriendo != null || a.sesionJuego != null ? null : () => _jugar(j),
                              child: const Text('Jugar'),
                            ),
                    ),
                  ),
              ]),
            AsyncError() => const Text('No se pudo leer la lista de juegos.'),
            _ => const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          },
          const SizedBox(height: 12),
          Text('Si un juego se ve raro o se cierra con menos resolución, vuelve a "Completa". Si el juego tiene su propio ajuste '
              'de gráficos, úsalo primero: suele funcionar mejor.', style: secundario),
        ],
      ]),
    );
  }
}

/// La resolución quedó cambiada (por ejemplo, si Optimo se cerró a mitad de una partida).
class _AvisoResolucion extends ConsumerWidget {
  const _AvisoResolucion(this.r);
  final ResolucionPantalla r;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final actual = r.anchoActual != null ? '${r.anchoActual} × ${r.altoActual}' : 'densidad ${r.densidadActual}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Tarjeta(
        titulo: 'La resolución está cambiada',
        icono: Icons.aspect_ratio,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Ahora: $actual. La original es ${r.ancho} × ${r.alto}.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: () async {
              final ok = await ref.read(servicioRendimientoProvider).fijarResolucion('reset', 'reset');
              ref.invalidate(resolucionProvider);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                content: Text(ok ? 'Listo: la pantalla volvió a su resolución original.' : 'Tu teléfono no permitió cambiarla.'),
              ));
            },
            icon: const Icon(Icons.restore),
            label: const Text('Volver a la original'),
          ),
        ]),
      ),
    );
  }
}

class _DialogoPrueba extends StatefulWidget {
  const _DialogoPrueba({required this.duracion, required this.texto});
  final Duration duracion;
  final String texto;

  @override
  State<_DialogoPrueba> createState() => _DialogoPruebaState();
}

class _DialogoPruebaState extends State<_DialogoPrueba> {
  late int _quedan = widget.duracion.inSeconds;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_quedan <= 1) {
        _timer?.cancel();
        Navigator.pop(context);
      } else {
        setState(() => _quedan--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text('Así se ve a ${widget.texto}'),
        content: Text('Vuelve a la resolución normal en $_quedan s.'),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Volver ya'))],
      );
}
