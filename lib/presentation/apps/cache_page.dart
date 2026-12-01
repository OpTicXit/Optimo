import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../comun/regreso.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

const comandoCacheAdb = 'adb shell pm trim-caches 999G';

/// Borrar la caché de las apps.
///
/// Android no deja que una app normal borre la caché de otras. Dos caminos honestos:
/// 1. Shizuku (permisos de ADB sin PC): `pm trim-caches` borra la de todas a la vez.
/// 2. Guía: Optimo abre la página de cada app elegida para tocar "Borrar caché".
/// En ambos casos se mide la caché antes y después.
class CachePage extends ConsumerStatefulWidget {
  const CachePage({super.key});

  @override
  ConsumerState<CachePage> createState() => _CachePageState();
}

class _CachePageState extends ConsumerState<CachePage> with WidgetsBindingObserver {
  final _sel = <String>{};
  bool _trabajando = false;
  String? _guia; // texto del paso actual en el modo guiado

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
    if (s == AppLifecycleState.resumed && !_trabajando) ref.invalidate(shizukuProvider);
  }

  int _cacheTotal(List<UsoApp> apps) => apps.fold<int>(0, (s, a) => s + (a.bytesCache ?? 0));

  /// Relee los tamaños y registra lo liberado.
  Future<void> _medirYRegistrar(int antes, int apps) async {
    ref.invalidate(apps30DiasProvider);
    final despues = _cacheTotal(await ref.read(apps30DiasProvider.future));
    final liberado = (antes - despues).clamp(0, antes);
    if (liberado > 0) {
      await ref.read(historialProvider.notifier).agregar(
            RegistroLimpieza(fecha: DateTime.now(), bytes: liberado, cantidad: apps, origen: OrigenLimpieza.cache),
          );
    }
    ref
      ..invalidate(revisionProvider)
      ..invalidate(almacenamientoProvider);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(liberado > 0 ? 'Liberaste ${fmtBytes(liberado)} de caché.' : 'No cambió el tamaño de la caché.'),
      ));
    }
  }

  Future<void> _borrarTodo(List<UsoApp> apps) async {
    setState(() => _trabajando = true);
    final antes = _cacheTotal(apps);
    final ok = await ref.read(servicioCacheProvider).borrarTodo();
    if (ok) {
      await _medirYRegistrar(antes, apps.where((a) => (a.bytesCache ?? 0) > 0).length);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Shizuku no pudo borrar la caché.')));
    }
    if (mounted) setState(() => _trabajando = false);
  }

  Future<void> _guiado(List<UsoApp> apps) async {
    final elegidas = apps.where((a) => _sel.contains(a.paquete)).toList();
    if (elegidas.isEmpty) return;
    final antes = _cacheTotal(apps);
    setState(() => _trabajando = true);
    final servicio = ref.read(servicioAppsProvider);
    for (var i = 0; i < elegidas.length; i++) {
      if (!mounted) return;
      setState(() => _guia = '${i + 1} de ${elegidas.length}: ${elegidas[i].nombre}. '
          'Toca Almacenamiento › Borrar caché y vuelve a Optimo.');
      final regreso = esperarRegreso();
      await servicio.abrirInfoApp(elegidas[i].paquete);
      await regreso;
    }
    if (!mounted) return;
    setState(() {
      _guia = null;
      _sel.clear();
    });
    await _medirYRegistrar(antes, elegidas.length);
    if (mounted) setState(() => _trabajando = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final todas = ref.watch(apps30DiasProvider).value ?? const <UsoApp>[];
    final conCache = [for (final a in todas) if ((a.bytesCache ?? 0) >= 50 * 1024 * 1024) a]
      ..sort((a, b) => (b.bytesCache ?? 0).compareTo(a.bytesCache ?? 0));
    final total = _cacheTotal(todas);
    final shizuku = ref.watch(shizukuProvider).value;
    final bytesSel = conCache.where((a) => _sel.contains(a.paquete)).fold<int>(0, (s, a) => s + (a.bytesCache ?? 0));
    return Scaffold(
      appBar: AppBar(title: const Text('Caché de las apps')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Tarjeta(
            titulo: 'Caché en total',
            icono: Icons.cached,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fmtBytes(total), style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text('Archivos temporales que las apps vuelven a crear con el uso. Borrarlos no quita tus datos ni '
                  'tus sesiones.', style: t.textTheme.bodySmall),
            ]),
          ),
          const SizedBox(height: 12),
          if (_guia != null)
            Card(
              color: t.colorScheme.primaryContainer,
              child: ListTile(leading: const Icon(Icons.touch_app), title: Text(_guia!)),
            ),
          _TarjetaShizuku(
            estado: shizuku,
            ocupado: _trabajando,
            alBorrar: () => _borrarTodo(todas),
          ),
          const SizedBox(height: 16),
          Text('O app por app', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          Text('Marca las apps y Optimo abrirá su página una tras otra para que toques "Borrar caché".',
              style: t.textTheme.bodySmall),
          const SizedBox(height: 4),
          for (final a in conCache)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _sel.contains(a.paquete),
              onChanged: _trabajando ? null : (v) => setState(() => v == true ? _sel.add(a.paquete) : _sel.remove(a.paquete)),
              secondary: a.icono == null
                  ? const Icon(Icons.android)
                  : Image.memory(Uint8List.fromList(a.icono!), width: 36, height: 36),
              title: Text(a.nombre),
              subtitle: Text('Caché: ${fmtBytes(a.bytesCache ?? 0)}'),
            ),
          if (conCache.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('Ninguna app tiene más de 50 MB de caché.')),
          if (_sel.isNotEmpty) ...[
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: _trabajando ? null : () => _guiado(todas),
              icon: const Icon(Icons.playlist_play),
              label: Text('Borrar a mano ${_sel.length} · ${fmtBytes(bytesSel)}'),
            ),
          ],
          const SizedBox(height: 20),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: const Text('¿Tienes computadora? Con ADB'),
            children: [
              const Text('Con el teléfono conectado y la depuración USB activa, este comando borra la caché de todas las apps:'),
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                decoration: BoxDecoration(color: t.colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Expanded(child: SelectableText(comandoCacheAdb, style: TextStyle(fontFamily: 'monospace'))),
                  IconButton(
                    tooltip: 'Copiar',
                    icon: const Icon(Icons.copy, size: 18),
                    onPressed: () => Clipboard.setData(const ClipboardData(text: comandoCacheAdb)),
                  ),
                ]),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TarjetaShizuku extends ConsumerWidget {
  const _TarjetaShizuku({required this.estado, required this.ocupado, required this.alBorrar});
  final EstadoShizuku? estado;
  final bool ocupado;
  final VoidCallback alBorrar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final s = estado;
    final servicio = ref.read(servicioCacheProvider);
    final (String texto, Widget boton) = switch (s) {
      null => ('Comprobando Shizuku…', const SizedBox.shrink()),
      EstadoShizuku(permitido: true) => (
          'Shizuku está listo. Optimo le pedirá a Android borrar la caché de todas las apps a la vez.',
          FilledButton.icon(
            onPressed: ocupado ? null : alBorrar,
            icon: ocupado
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.cleaning_services),
            label: const Text('Borrar la caché de todas las apps'),
          ),
        ),
      EstadoShizuku(activo: true) => (
          'Shizuku está activo. Falta que le des permiso a Optimo.',
          FilledButton(
            onPressed: () async {
              await servicio.pedirPermiso();
              ref.invalidate(shizukuProvider);
            },
            child: const Text('Dar permiso a Optimo'),
          ),
        ),
      EstadoShizuku(instalado: true) => (
          'Shizuku está instalado pero no está activo. Ábrelo y toca "Iniciar" (por depuración inalámbrica).',
          FilledButton.tonal(onPressed: () => servicio.abrirShizuku(instalado: true), child: const Text('Abrir Shizuku')),
        ),
      _ => (
          'Para borrar la caché de todas las apps con un toque, instala Shizuku: una app gratuita que da a Optimo '
              'los mismos permisos que ADB, sin root y sin computadora (Android 11 o superior).',
          FilledButton.tonal(onPressed: () => servicio.abrirShizuku(instalado: false), child: const Text('Instalar Shizuku')),
        ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(s?.permitido == true ? Icons.bolt : Icons.extension_outlined, color: Paleta.menta),
            const SizedBox(width: 8),
            Expanded(
              child: Text('Todas a la vez (Shizuku)', style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(texto),
          const SizedBox(height: 12),
          boton,
        ]),
      ),
    );
  }
}
