import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/debloat.dart';
import '../../domain/servicios.dart';
import '../apps/cache_page.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

final listasPaquetesProvider = FutureProvider.autoDispose<ListasPaquetes?>((ref) => ref.watch(servicioRendimientoProvider).listas());

final juegosProvider = FutureProvider.autoDispose<List<UsoApp>>((ref) => ref.watch(servicioAppsProvider).juegos());

void _noPermitido(BuildContext context) => ScaffoldMessenger.of(context)
    .showSnackBar(const SnackBar(content: Text('Tu teléfono no permitió este cambio.')));

class SinShizuku extends StatelessWidget {
  const SinShizuku({super.key});

  @override
  Widget build(BuildContext context) => Tarjeta(
        titulo: 'Necesita Shizuku',
        icono: Icons.extension_outlined,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Estos cambios necesitan permisos de ADB. Con Shizuku se hacen desde el teléfono, sin computadora y sin root.'),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CachePage())),
            icon: const Icon(Icons.extension_outlined),
            label: const Text('Configurar Shizuku'),
          ),
        ]),
      );
}

class IconoApp extends StatelessWidget {
  const IconoApp(this.app, {super.key});
  final UsoApp app;

  @override
  Widget build(BuildContext context) => app.icono == null
      ? Icon(Icons.android, color: Theme.of(context).colorScheme.onSurfaceVariant)
      : ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.memory(Uint8List.fromList(app.icono!), width: 36, height: 36, gaplessPlayback: true),
        );
}

// --- Debloat ---

class DebloatPage extends ConsumerStatefulWidget {
  const DebloatPage({super.key});

  @override
  ConsumerState<DebloatPage> createState() => _DebloatPageState();
}

class _DebloatPageState extends ConsumerState<DebloatPage> {
  final _ocupados = <String>{};

  Future<bool> _hacer(AccionPaquete a, String paquete) async {
    setState(() => _ocupados.add(paquete));
    final ok = await ref.read(servicioRendimientoProvider).accion(a, paquete);
    ref.invalidate(listasPaquetesProvider);
    if (mounted) {
      setState(() => _ocupados.remove(paquete));
      if (!ok) _noPermitido(context);
    }
    return ok;
  }

  Future<void> _quitar(AppPreinstalada app) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Quitar ${app.nombre}?'),
        content: const Text('Se borran sus actualizaciones y sus datos, y libera ese espacio. La app original queda guardada en el sistema: '
            'puedes restaurarla aquí mismo cuando quieras.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Quitar')),
        ],
      ),
    );
    if (si == true) await _hacer(AccionPaquete.quitar, app.paquete);
  }

  Future<void> _desactivarSinAviso(List<AppPreinstalada> apps) async {
    final si = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Desactivar ${apps.length} apps?'),
        content: Text('${apps.map((a) => a.nombre).join(', ')}.\n\nSe pueden volver a activar una por una cuando quieras.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Desactivar')),
        ],
      ),
    );
    if (si != true) return;
    for (final a in apps) {
      if (!mounted) return;
      await _hacer(AccionPaquete.desactivar, a.paquete);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final listas = ref.watch(listasPaquetesProvider);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(title: const Text('Apps preinstaladas')),
      body: switch (listas) {
        AsyncData(value: null) => ListView(padding: const EdgeInsets.all(16), children: const [SinShizuku()]),
        AsyncData(value: final ListasPaquetes l) => () {
            final estados = estadosCatalogo(activas: l.activas, desactivadas: l.desactivadas, todasConQuitadas: l.todas);
            final presentes = [for (final a in appsPreinstaladas) if (estados.containsKey(a.paquete)) a];
            final sinAviso = [for (final a in presentes) if (a.nota == null && estados[a.paquete] == EstadoPaquete.activa) a];
            final marcas = {for (final a in presentes) a.marca};
            final apagadas = estados.values.where((e) => e != EstadoPaquete.activa).length;
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
              Text(
                'Solo aparecen apps de una lista revisada que es seguro desactivar; nunca apps críticas del sistema. '
                'Desactivar la detiene por completo y se deshace con un toque.',
                style: secundario,
              ),
              const SizedBox(height: 12),
              if (presentes.isEmpty)
                const Tarjeta(
                  titulo: 'Nada que quitar',
                  icono: Icons.check_circle_outline,
                  child: Text('Tu teléfono no tiene ninguna de las apps preinstaladas de la lista.'),
                )
              else ...[
                Text('${presentes.length} encontradas · $apagadas desactivadas o quitadas', style: t.textTheme.titleSmall),
                if (sinAviso.length > 1) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _ocupados.isEmpty ? () => _desactivarSinAviso(sinAviso) : null,
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: Text('Desactivar las ${sinAviso.length} sin aviso'),
                  ),
                ],
                for (final marca in marcas) ...[
                  const SizedBox(height: 16),
                  Text(marca, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  for (final a in presentes.where((a) => a.marca == marca))
                    _FilaDebloat(
                      app: a,
                      estado: estados[a.paquete]!,
                      delSistema: !l.usuario.contains(a.paquete),
                      ocupado: _ocupados.contains(a.paquete),
                      alCambiar: (activa) => _hacer(activa ? AccionPaquete.activar : AccionPaquete.desactivar, a.paquete),
                      alQuitar: () => _quitar(a),
                      alRestaurar: () => _hacer(AccionPaquete.restaurar, a.paquete),
                    ),
                ],
              ],
            ]);
          }(),
        AsyncError() => const Center(child: Text('No se pudo leer la lista de apps.')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _FilaDebloat extends StatelessWidget {
  const _FilaDebloat({
    required this.app,
    required this.estado,
    required this.delSistema,
    required this.ocupado,
    required this.alCambiar,
    required this.alQuitar,
    required this.alRestaurar,
  });
  final AppPreinstalada app;
  final EstadoPaquete estado;
  final bool delSistema, ocupado;
  final ValueChanged<bool> alCambiar;
  final VoidCallback alQuitar, alRestaurar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(app.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(app.queHace, style: secundario),
              if (app.nota != null) ...[
                const SizedBox(height: 2),
                Text(app.nota!, style: t.textTheme.bodySmall?.copyWith(color: Paleta.ambar)),
              ],
              if (estado == EstadoPaquete.quitada) ...[
                const SizedBox(height: 2),
                Text('Quitada', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
              ],
            ]),
          ),
          if (ocupado)
            const Padding(padding: EdgeInsets.all(12), child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (estado == EstadoPaquete.quitada)
            TextButton(onPressed: alRestaurar, child: const Text('Restaurar'))
          else ...[
            Switch(value: estado == EstadoPaquete.activa, onChanged: alCambiar),
            if (delSistema)
              PopupMenuButton<int>(
                tooltip: 'Más opciones',
                onSelected: (_) => alQuitar(),
                itemBuilder: (_) => const [PopupMenuItem(value: 0, child: Text('Quitar (libera espacio)'))],
              ),
          ],
        ]),
      ),
    );
  }
}

// --- Segundo plano ---

class SegundoPlanoPage extends ConsumerStatefulWidget {
  const SegundoPlanoPage({super.key});

  @override
  ConsumerState<SegundoPlanoPage> createState() => _SegundoPlanoPageState();
}

class _SegundoPlanoPageState extends ConsumerState<SegundoPlanoPage> {
  Map<String, bool>? _restringidas;
  final _ocupados = <String>{};
  bool _cargando = false;

  Future<void> _leer(List<String> paquetes) async {
    if (_cargando || _restringidas != null) return;
    _cargando = true;
    final r = await ref.read(servicioRendimientoProvider).segundoPlano(paquetes);
    if (mounted) setState(() => _restringidas = r ?? {});
  }

  Future<void> _cambiar(String paquete, bool restringir) async {
    setState(() => _ocupados.add(paquete));
    final ok = await ref.read(servicioRendimientoProvider).accion(restringir ? AccionPaquete.restringir : AccionPaquete.permitir, paquete);
    if (!mounted) return;
    setState(() {
      _ocupados.remove(paquete);
      if (ok) _restringidas = {...?_restringidas, paquete: restringir};
    });
    if (!ok) _noPermitido(context);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final listas = ref.watch(listasPaquetesProvider);
    final acceso = ref.watch(accesoUsoProvider).value ?? false;
    final apps = ref.watch(apps30DiasProvider).value;
    Widget cuerpo;
    if (listas case AsyncData(value: null)) {
      cuerpo = const SinShizuku();
    } else if (!acceso) {
      cuerpo = Tarjeta(
        titulo: 'Falta el acceso de uso',
        icono: Icons.query_stats,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Para ordenar tus apps de la menos a la más usada, Optimo necesita ver cuánto usas cada una.'),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: () => ref.read(servicioAppsProvider).abrirAjustesAccesoUso(),
            child: const Text('Dar acceso de uso'),
          ),
        ]),
      );
    } else if (listas.value == null || apps == null) {
      cuerpo = const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()));
    } else {
      final deUsuario = listas.value!.usuario;
      final candidatas = [for (final a in apps) if (deUsuario.contains(a.paquete)) a]
        ..sort((a, b) => a.tiempoPrimerPlanoMs.compareTo(b.tiempoPrimerPlanoMs));
      _leer([for (final a in candidatas) a.paquete]);
      final r = _restringidas;
      cuerpo = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (r == null)
          const LinearProgressIndicator()
        else
          Text('${r.values.where((v) => v).length} restringidas', style: t.textTheme.titleSmall),
        for (final a in candidatas)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: SwitchListTile(
              secondary: IconoApp(a),
              title: Text(a.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                a.tiempoPrimerPlanoMs < 60000 ? 'Casi sin uso en 30 días' : '${(a.tiempoPrimerPlanoMs / 60000).round()} min en 30 días',
                style: secundario,
              ),
              value: r?[a.paquete] ?? false,
              onChanged: r == null || _ocupados.contains(a.paquete) ? null : (v) => _cambiar(a.paquete, v),
            ),
          ),
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Apps en segundo plano')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text(
          'Una app restringida no puede trabajar ni despertarse cuando no la estás usando: ahorra batería y memoria. '
          'Funciona normal al abrirla.',
          style: secundario,
        ),
        const SizedBox(height: 6),
        Text('No restrinjas apps de mensajes, alarmas, salud o música: sus notificaciones llegarían tarde.',
            style: t.textTheme.bodySmall?.copyWith(color: Paleta.ambar)),
        const SizedBox(height: 12),
        cuerpo,
      ]),
    );
  }
}

// --- Compilar juegos ---

class CompilarJuegosPage extends ConsumerStatefulWidget {
  const CompilarJuegosPage({super.key});

  @override
  ConsumerState<CompilarJuegosPage> createState() => _CompilarJuegosPageState();
}

class _CompilarJuegosPageState extends ConsumerState<CompilarJuegosPage> {
  String? _ocupado;

  Future<void> _compilar(UsoApp juego, {required bool maximo}) async {
    setState(() => _ocupado = juego.paquete);
    final ok = await ref
        .read(servicioRendimientoProvider)
        .accion(maximo ? AccionPaquete.compilarMaximo : AccionPaquete.compilarNormal, juego.paquete);
    if (ok) {
      await ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(
            compilados: maximo ? {...a.compilados, juego.paquete} : ({...a.compilados}..remove(juego.paquete)),
          ));
    }
    if (!mounted) return;
    setState(() => _ocupado = null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(!ok
          ? 'Tu teléfono no permitió compilar ${juego.nombre}.'
          : (maximo ? '${juego.nombre} quedó compilado al máximo.' : '${juego.nombre} volvió a lo normal.')),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final listas = ref.watch(listasPaquetesProvider);
    final juegos = ref.watch(juegosProvider);
    final compilados = ref.watch(ajustesProvider.select((a) => a.compilados));
    return Scaffold(
      appBar: AppBar(title: const Text('Compilar juegos')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
        Text(
          'Android compila cada app solo en parte, para ahorrar espacio. Compilarla completa hace que abra más rápido y '
          'tenga menos tirones la primera vez que carga cada parte del juego. No sube los FPS máximos.',
          style: secundario,
        ),
        const SizedBox(height: 6),
        Text('Ocupa algo más de espacio y tarda uno o dos minutos por juego. Al actualizarse el juego, Android vuelve a lo normal.',
            style: secundario),
        const SizedBox(height: 12),
        if (listas case AsyncData(value: null))
          const SinShizuku()
        else
          switch (juegos) {
            AsyncData(value: final l) when l.isEmpty => const Tarjeta(
                titulo: 'Sin juegos',
                icono: Icons.sports_esports_outlined,
                child: Text('No encontramos juegos instalados.'),
              ),
            AsyncData(value: final l) => Column(children: [
                for (final j in l)
                  Card(
                    margin: const EdgeInsets.only(top: 8),
                    child: ListTile(
                      leading: IconoApp(j),
                      title: Text(j.nombre, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(compilados.contains(j.paquete) ? 'Compilado al máximo' : 'Normal',
                          style: TextStyle(color: compilados.contains(j.paquete) ? t.colorScheme.primary : t.colorScheme.onSurfaceVariant)),
                      trailing: _ocupado == j.paquete
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : TextButton(
                              onPressed: _ocupado != null ? null : () => _compilar(j, maximo: !compilados.contains(j.paquete)),
                              child: Text(compilados.contains(j.paquete) ? 'Volver a normal' : 'Compilar'),
                            ),
                    ),
                  ),
              ]),
            AsyncError() => const Text('No se pudo leer la lista de juegos.'),
            _ => const Center(child: CircularProgressIndicator()),
          },
      ]),
    );
  }
}
