import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/perfiles.dart';
import '../apps/cache_page.dart';
import '../guiado/consejo.dart';
import '../providers.dart';

final _hardwareProvider = FutureProvider<Hardware>((ref) => ref.watch(servicioDispositivoProvider).hardware());
final _juegosProvider = FutureProvider<List<UsoApp>>((ref) => ref.watch(servicioAppsProvider).juegos());

/// Ajustes del sistema con Shizuku: perfiles (juegos, diario, ahorro), modo de juego, red y pantalla.
/// Solo toca ajustes de una lista cerrada y guarda los valores originales antes del primer cambio.
class SistemaPage extends ConsumerStatefulWidget {
  const SistemaPage({super.key});

  @override
  ConsumerState<SistemaPage> createState() => _SistemaPageState();
}

class _SistemaPageState extends ConsumerState<SistemaPage> {
  Map<String, String?>? _valores;
  bool _ocupado = false;

  @override
  void initState() {
    super.initState();
    _leer();
  }

  Future<void> _leer() async {
    final v = await ref.read(servicioCacheProvider).leerAjustes(ClaveSistema.todas);
    if (mounted) setState(() => _valores = v);
  }

  /// Guarda los valores actuales la primera vez, para poder restaurarlos.
  Future<Map<String, String?>> _originales() async {
    final a = ref.read(ajustesProvider);
    if (a.originalesSistema != null) return a.originalesSistema!;
    final v = _valores ?? await ref.read(servicioCacheProvider).leerAjustes(ClaveSistema.todas) ?? const {};
    await ref.read(ajustesProvider.notifier).cambiar((x) => x.copyWith(originalesSistema: Map.of(v)));
    return v;
  }

  Future<bool> _aplicar(List<CambioAjuste> cambios, String mensaje) async {
    setState(() => _ocupado = true);
    await _originales();
    final servicio = ref.read(servicioCacheProvider);
    var ok = 0;
    for (final c in cambios) {
      if (await servicio.escribirAjuste(c.clave, c.valor)) ok++;
    }
    await _leer();
    ref
      ..invalidate(estadoSistemaProvider)
      ..invalidate(revisionProvider);
    if (mounted) {
      setState(() => _ocupado = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok == cambios.length ? mensaje : 'Se aplicaron $ok de ${cambios.length} ajustes. Tu teléfono no permite el resto.'),
      ));
    }
    return ok > 0;
  }

  Future<void> _perfil(Perfil p, double refrescoMax) async {
    final originales = await _originales();
    final ok = await _aplicar(cambiosDePerfil(p, refrescoMaxHz: refrescoMax, originales: originales),
        'Perfil "${describirPerfil(p, refrescoMaxHz: refrescoMax).titulo}" activado');
    if (ok) await ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(perfilActivo: p.name));
    // En "Juegos", los juegos marcados pasan a modo rendimiento.
    if (p == Perfil.juegos) {
      final modos = ref.read(ajustesProvider).modosJuego;
      for (final e in modos.entries) {
        await ref.read(servicioCacheProvider).modoJuego(e.key, e.value);
      }
    }
  }

  Future<void> _restaurar() async {
    final a = ref.read(ajustesProvider);
    final originales = a.originalesSistema;
    if (originales == null) return;
    await _aplicar(cambiosRestaurar(originales), 'Se restauraron los valores originales');
    for (final p in a.modosJuego.keys) {
      await ref.read(servicioCacheProvider).modoJuego(p, 'standard');
    }
    await ref.read(ajustesProvider.notifier).cambiar(
          (x) => x.copyWith(borrarOriginales: true, borrarPerfil: true, modosJuego: const {}),
        );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final shizuku = ref.watch(shizukuProvider).value;
    final hw = ref.watch(_hardwareProvider).value;
    final a = ref.watch(ajustesProvider);
    final refrescoMax = (hw?.refrescoMaxHz ?? 0) > 0 ? hw!.refrescoMaxHz : 60.0;
    final v = _valores ?? const <String, String?>{};

    if (shizuku != null && !shizuku.permitido) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ajustes del sistema')),
        body: ListView(padding: const EdgeInsets.all(24), children: [
          Icon(Icons.extension_outlined, size: 72, color: t.colorScheme.primary),
          const SizedBox(height: 16),
          Text('Necesita Shizuku', textAlign: TextAlign.center, style: t.textTheme.titleLarge),
          const SizedBox(height: 12),
          const Text('Estos ajustes están en las Opciones de desarrollador y en ajustes ocultos del sistema. '
              'Android solo deja cambiarlos con permisos de ADB, que Optimo obtiene con Shizuku.'),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CachePage())),
            child: const Text('Configurar Shizuku'),
          ),
        ]),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ajustes del sistema'),
        bottom: _ocupado ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator()) : null,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const ConsejoGuiado('Elige un perfil según lo que vayas a hacer. Todo se puede deshacer con "Restaurar valores originales".'),
          Text('Perfiles', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          for (final p in Perfil.values) ...[
            _TarjetaPerfil(
              perfil: p,
              descripcion: describirPerfil(p, refrescoMaxHz: refrescoMax),
              activo: a.perfilActivo == p.name,
              ocupado: _ocupado,
              alAplicar: () => _perfil(p, refrescoMax),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 12),
          _Seccion('Pantalla', Icons.monitor, [
            Text('Tasa de refresco', style: t.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              emptySelectionAllowed: true,
              segments: [
                const ButtonSegment(value: 'auto', label: Text('Automática')),
                const ButtonSegment(value: '60', label: Text('60 Hz')),
                if (refrescoMax > 61) ButtonSegment(value: 'max', label: Text('${refrescoMax.round()} Hz')),
              ],
              selected: {
                switch ((v[ClaveSistema.refrescoMin], v[ClaveSistema.refrescoMax])) {
                  (final mn?, _) when double.tryParse(mn) == refrescoMax && refrescoMax > 61 => 'max',
                  (_, final mx?) when double.tryParse(mx) == 60 => '60',
                  _ => 'auto',
                },
              },
              onSelectionChanged: _ocupado || _valores == null
                  ? null
                  : (s) async {
                      if (s.isEmpty) return;
                      final o = await _originales();
                      final max = refrescoMax.round().toString();
                      await _aplicar(
                        switch (s.first) {
                          '60' => const [CambioAjuste(ClaveSistema.refrescoMax, '60'), CambioAjuste(ClaveSistema.refrescoMin, '60')],
                          'max' => [CambioAjuste(ClaveSistema.refrescoMax, max), CambioAjuste(ClaveSistema.refrescoMin, max)],
                          _ => [
                              CambioAjuste(ClaveSistema.refrescoMax, o[ClaveSistema.refrescoMax]),
                              CambioAjuste(ClaveSistema.refrescoMin, o[ClaveSistema.refrescoMin]),
                            ],
                        },
                        'Tasa de refresco actualizada',
                      );
                    },
            ),
            const SizedBox(height: 6),
            Text('Más Hz se ve más fluido pero gasta más batería. "Automática" deja que el teléfono decida.',
                style: t.textTheme.bodySmall),
            const SizedBox(height: 16),
            Text('Animaciones', style: t.textTheme.titleSmall),
            const SizedBox(height: 8),
            SegmentedButton<String>(
              emptySelectionAllowed: true,
              segments: const [
                ButtonSegment(value: '0', label: Text('Sin animación')),
                ButtonSegment(value: '0.5', label: Text('0,5x')),
                ButtonSegment(value: '1', label: Text('1x')),
              ],
              selected: {
                switch (double.tryParse(v[ClaveSistema.animador] ?? '1') ?? 1) {
                  0 => '0',
                  0.5 => '0.5',
                  1 => '1',
                  _ => '1',
                },
              },
              onSelectionChanged: _ocupado || _valores == null
                  ? null
                  : (s) {
                      if (s.isEmpty) return;
                      _aplicar([for (final c in ClaveSistema.animaciones) CambioAjuste(c, s.first)], 'Animaciones actualizadas');
                    },
            ),
          ]),
          const SizedBox(height: 12),
          _Seccion('Red', Icons.wifi, [
            Text('DNS privado', style: t.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text('Resuelve las direcciones de internet con un servidor rápido y cifrado. Puede bajar un poco la latencia.',
                style: t.textTheme.bodySmall),
            RadioGroup<OpcionDns>(
              groupValue: dnsActual(v),
              onChanged: (o) async {
                if (o == null || _ocupado || _valores == null) return;
                final orig = await _originales();
                await _aplicar(cambiosDns(o, orig), 'DNS: ${nombresDns[o]}');
              },
              child: Column(children: [
                for (final o in OpcionDns.values)
                  RadioListTile<OpcionDns>(contentPadding: EdgeInsets.zero, dense: true, value: o, title: Text(nombresDns[o]!)),
              ]),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Datos móviles siempre listos'),
              subtitle: const Text('Cambio más rápido de Wi-Fi a datos (útil en juegos y llamadas). Apagado ahorra batería.'),
              value: v[ClaveSistema.datosSiempre] != '0',
              onChanged: _ocupado || _valores == null
                  ? null
                  : (b) => _aplicar([CambioAjuste(ClaveSistema.datosSiempre, b ? '1' : '0')], 'Datos móviles actualizados'),
            ),
          ]),
          const SizedBox(height: 12),
          _Seccion('Batería', Icons.battery_saver, [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ahorro de batería de Android'),
              subtitle: const Text('Limita el procesador y las apps en segundo plano para que la carga dure más.'),
              value: v[ClaveSistema.ahorro] == '1',
              onChanged: _ocupado || _valores == null
                  ? null
                  : (b) => _aplicar([CambioAjuste(ClaveSistema.ahorro, b ? '1' : '0')], 'Ahorro de batería actualizado'),
            ),
          ]),
          const SizedBox(height: 12),
          const _SeccionJuegos(),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: a.originalesSistema == null || _ocupado ? null : _restaurar,
            icon: const Icon(Icons.settings_backup_restore),
            label: const Text('Restaurar valores originales'),
          ),
          const SizedBox(height: 8),
          Text(
            a.originalesSistema == null
                ? 'Todavía no se ha cambiado nada. Al aplicar el primer ajuste, Optimo guarda los valores actuales.'
                : 'Vuelve todo a como estaba antes de usar estos ajustes.',
            textAlign: TextAlign.center,
            style: t.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _TarjetaPerfil extends StatelessWidget {
  const _TarjetaPerfil({required this.perfil, required this.descripcion, required this.activo, required this.ocupado, required this.alAplicar});
  final Perfil perfil;
  final DescripcionPerfil descripcion;
  final bool activo, ocupado;
  final VoidCallback alAplicar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final icono = switch (perfil) {
      Perfil.juegos => Icons.sports_esports,
      Perfil.diario => Icons.wb_sunny_outlined,
      Perfil.ahorro => Icons.battery_saver,
    };
    return Container(
      decoration: BoxDecoration(
        color: t.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: activo ? t.colorScheme.primary : t.colorScheme.outlineVariant, width: activo ? 2 : 1),
        boxShadow: activo ? brilloNeon(context, intensidad: 0.6) : null,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(icono, color: t.colorScheme.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(descripcion.titulo, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              Text(descripcion.resumen, style: t.textTheme.bodySmall),
            ]),
          ),
          if (activo)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(color: t.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(999)),
              child: Text('Activo', style: TextStyle(color: t.colorScheme.primary, fontWeight: FontWeight.w700)),
            ),
        ]),
        const SizedBox(height: 10),
        for (final e in descripcion.efectos)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check, size: 16, color: t.colorScheme.primary),
              const SizedBox(width: 6),
              Expanded(child: Text(e, style: t.textTheme.bodySmall)),
            ]),
          ),
        const SizedBox(height: 6),
        Text('Costo: ${descripcion.costo}', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: activo
              ? OutlinedButton(onPressed: ocupado ? null : alAplicar, child: const Text('Volver a aplicar'))
              : FilledButton(onPressed: ocupado ? null : alAplicar, child: Text('Activar ${descripcion.titulo.toLowerCase()}')),
        ),
      ]),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion(this.titulo, this.icono, this.hijos);
  final String titulo;
  final IconData icono;
  final List<Widget> hijos;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icono, color: t.colorScheme.primary),
            const SizedBox(width: 8),
            Text(titulo, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 12),
          ...hijos,
        ]),
      ),
    );
  }
}

/// Modo de juego por juego (Android 12+, Game Mode API).
class _SeccionJuegos extends ConsumerWidget {
  const _SeccionJuegos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final sdk = ref.watch(infoProvider).value?.sdk ?? 0;
    final juegos = ref.watch(_juegosProvider);
    final modos = ref.watch(ajustesProvider.select((a) => a.modosJuego));
    return _Seccion('Juegos', Icons.sports_esports, [
      if (sdk > 0 && sdk < 31)
        const Text('El modo de juego necesita Android 12 o superior.')
      else ...[
        Text('Modo por juego: "Rendimiento" pide más potencia, "Batería" la reduce. Cuánto se nota depende del juego y del teléfono.',
            style: t.textTheme.bodySmall),
        const SizedBox(height: 8),
        switch (juegos) {
          AsyncData(:final value) when value.isEmpty => const Text('No encontramos juegos instalados.'),
          AsyncData(:final value) => Column(children: [
              for (final j in value)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      if (j.icono != null)
                        Image.memory(Uint8List.fromList(j.icono!), width: 28, height: 28, cacheWidth: 84)
                      else
                        const Icon(Icons.videogame_asset),
                      const SizedBox(width: 10),
                      Expanded(child: Text(j.nombre, style: const TextStyle(fontWeight: FontWeight.w600))),
                    ]),
                    const SizedBox(height: 6),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: 'performance', label: Text('Rendimiento')),
                        ButtonSegment(value: 'standard', label: Text('Normal')),
                        ButtonSegment(value: 'battery', label: Text('Batería')),
                      ],
                      selected: {modos[j.paquete] ?? 'standard'},
                      onSelectionChanged: (s) async {
                        final ok = await ref.read(servicioCacheProvider).modoJuego(j.paquete, s.first);
                        await ref.read(ajustesProvider.notifier).cambiar(
                              (a) => a.copyWith(modosJuego: {...a.modosJuego, j.paquete: s.first}),
                            );
                        if (!ok && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('${j.nombre} no admite el modo de juego en este teléfono.')),
                          );
                        }
                      },
                    ),
                  ]),
                ),
            ]),
          AsyncError() => const Text('No se pudo leer la lista de juegos.'),
          _ => const LinearProgressIndicator(),
        },
      ],
    ]);
  }
}
