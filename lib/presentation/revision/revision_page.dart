import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/logica/revision.dart';
import '../../domain/servicios.dart';
import '../comun/tarjeta.dart';
import '../guiado/consejo.dart';
import '../providers.dart';
import '../apps/apps_sin_uso_page.dart';
import '../apps/cache_page.dart';
import 'modo_avanzado_page.dart';

Color colorPuntuacion(int p) => p >= 85 ? Paleta.menta : (p >= 60 ? Paleta.ambar : Paleta.coral);

/// Revisión del teléfono: analiza lo que de verdad afecta la fluidez y propone ajustes concretos.
class RevisionPage extends ConsumerWidget {
  const RevisionPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(revisionProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Revisión del teléfono'),
        actions: [
          IconButton(
            tooltip: 'Modo avanzado (ADB)',
            icon: const Icon(Icons.terminal),
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ModoAvanzadoPage())),
          ),
        ],
      ),
      body: switch (r) {
        AsyncData(:final value) => RefreshIndicator(
            onRefresh: () async => _revisarDeNuevo(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                const ConsejoGuiado('Cada recomendación tiene un botón que te lleva al lugar exacto para resolverla. Empieza por las rojas.'),
                Entrada(indice: 0, child: _Puntuacion(value, alRevisar: () => _revisarDeNuevo(ref))),
                const SizedBox(height: 16),
                if (value.pendientes.isNotEmpty) ...[
                  Text('Recomendaciones (${value.pendientes.length})',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  for (final (i, h) in value.pendientes.indexed) ...[
                    Entrada(indice: i + 1, child: _TarjetaHallazgo(h)),
                    const SizedBox(height: 10),
                  ],
                ],
                const SizedBox(height: 8),
                Text('En orden (${value.enOrden.length})',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                for (final h in value.enOrden)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: const Icon(Icons.check_circle, color: Paleta.menta),
                    title: Text(h.titulo),
                    subtitle: Text(h.detalle),
                    trailing: h.accion == AccionRevision.animaciones ? _BotonAnimaciones(compacto: true) : null,
                  ),
                const SizedBox(height: 12),
                Text(
                  'La puntuación cuenta cuántas cosas están en orden; no es una medida de velocidad. '
                  'Optimo no toca archivos del sistema (Android no lo permite sin root) y solo cambia algo '
                  'por su cuenta en el modo avanzado: la velocidad de las animaciones.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        AsyncError(:final error) => Center(
            child: Padding(padding: const EdgeInsets.all(24), child: Text('No se pudo completar la revisión: $error')),
          ),
        _ => const _Analizando(),
      },
    );
  }
}

void _revisarDeNuevo(WidgetRef ref) {
  ref
    ..invalidate(almacenamientoProvider)
    ..invalidate(bateriaProvider)
    ..invalidate(estadoSistemaProvider)
    ..invalidate(accesoUsoProvider)
    ..invalidate(revisionProvider);
}

class _Analizando extends StatelessWidget {
  const _Analizando();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(width: 72, height: 72, child: CircularProgressIndicator(strokeWidth: 6)),
          const SizedBox(height: 20),
          Text('Revisando almacenamiento, temperatura, ajustes y apps…', style: Theme.of(context).textTheme.bodyLarge),
        ]),
      );
}

class _Puntuacion extends StatelessWidget {
  const _Puntuacion(this.r, {required this.alRevisar});
  final ResultadoRevision r;
  final VoidCallback alRevisar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final p = r.puntuacion;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(children: [
          SizedBox(
            width: 110,
            height: 110,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: p / 100),
              duration: const Duration(milliseconds: 1000),
              curve: Curves.easeOutCubic,
              builder: (_, v, _) => Stack(alignment: Alignment.center, children: [
                SizedBox.expand(
                  child: CircularProgressIndicator(
                    value: v,
                    strokeWidth: 10,
                    strokeCap: StrokeCap.round,
                    color: colorPuntuacion(p),
                    backgroundColor: t.colorScheme.surfaceContainerHighest,
                  ),
                ),
                Text('${(v * 100).round()}', style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                p >= 85 ? 'Tu teléfono está en buena forma' : (p >= 60 ? 'Hay algunas mejoras posibles' : 'Conviene hacer ajustes'),
                style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text('${r.pendientes.length} recomendaciones · ${r.enOrden.length} en orden', style: t.textTheme.bodySmall),
              const SizedBox(height: 8),
              TextButton.icon(onPressed: alRevisar, icon: const Icon(Icons.refresh), label: const Text('Revisar de nuevo')),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _TarjetaHallazgo extends ConsumerWidget {
  const _TarjetaHallazgo(this.h);
  final Hallazgo h;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final importante = h.gravedad == Gravedad.importante;
    final color = importante ? Paleta.coral : Paleta.ambar;
    final servicio = ref.read(servicioRevisionProvider);
    Widget? boton = switch (h.accion) {
      AccionRevision.limpiar => FilledButton.tonal(
          onPressed: () {
            Navigator.pop(context);
            ref.read(pestanaProvider.notifier).ir(1);
          },
          child: const Text('Ir a Limpiar'),
        ),
      AccionRevision.animaciones => _BotonAnimaciones(),
      AccionRevision.ahorroBateria => FilledButton.tonal(
          onPressed: () => servicio.abrirAjuste(AjusteSistema.ahorroBateria),
          child: const Text('Abrir ajustes de batería'),
        ),
      AccionRevision.fondo => FilledButton.tonal(
          onPressed: () => servicio.abrirAjuste(AjusteSistema.fondo),
          child: const Text('Cambiar fondo'),
        ),
      AccionRevision.actualizar => FilledButton.tonal(
          onPressed: () => servicio.abrirAjuste(AjusteSistema.actualizacion),
          child: const Text('Buscar actualización'),
        ),
      AccionRevision.verApps => FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const AppsSinUsoPage())),
          icon: const Icon(Icons.checklist),
          label: Text('Seleccionar y desinstalar (${h.apps.length})'),
        ),
      AccionRevision.verCaches => FilledButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CachePage())),
          icon: const Icon(Icons.cleaning_services),
          label: const Text('Borrar caché'),
        ),
      AccionRevision.accesoUso => FilledButton.tonal(
          onPressed: () => ref.read(servicioAppsProvider).abrirAjustesAccesoUso(),
          child: const Text('Activar acceso de uso'),
        ),
      _ => null,
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(importante ? Icons.error_outline : Icons.tips_and_updates_outlined, color: color),
            const SizedBox(width: 10),
            Expanded(
              child: Text(h.titulo, style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
            ),
          ]),
          const SizedBox(height: 6),
          Text(h.detalle, style: t.textTheme.bodyMedium),
          if (h.apps.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final a in h.apps.take(3))
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: a.icono == null
                    ? const Icon(Icons.android)
                    : Image.memory(Uint8List.fromList(a.icono!), width: 32, height: 32),
                title: Text(a.nombre),
                subtitle: Text(h.accion == AccionRevision.verCaches
                    ? 'Caché: ${fmtBytes(a.bytesCache ?? 0)}'
                    : (a.bytesTotal == null ? 'Sin uso reciente' : 'Ocupa ${fmtBytes(a.bytesTotal!)}')),
                trailing: const Icon(Icons.open_in_new, size: 18),
                onTap: () => ref.read(servicioAppsProvider).abrirInfoApp(a.paquete),
              ),
            if (h.apps.length > 3) Text('y ${h.apps.length - 3} más', style: t.textTheme.bodySmall),
          ],
          if (boton != null) ...[const SizedBox(height: 12), boton],
        ]),
      ),
    );
  }
}

/// Botón de animaciones: aplica 0,5x con el modo avanzado o guía a Opciones de desarrollador.
class _BotonAnimaciones extends ConsumerWidget {
  const _BotonAnimaciones({this.compacto = false});
  final bool compacto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(estadoSistemaProvider).value;
    if (s == null) return const SizedBox.shrink();
    final servicio = ref.read(servicioRevisionProvider);
    if (!s.puedeEscribir) {
      if (compacto) return const SizedBox.shrink();
      return Wrap(spacing: 8, runSpacing: 8, children: [
        FilledButton.tonal(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ModoAvanzadoPage())),
          child: const Text('Aplicar con un toque (ADB)'),
        ),
        OutlinedButton(
          onPressed: () => mostrarGuiaAnimaciones(context, ref),
          child: const Text('Hacerlo a mano'),
        ),
      ]);
    }
    Future<void> fijar(double e) async {
      final ok = await servicio.fijarAnimaciones(e);
      ref
        ..invalidate(estadoSistemaProvider)
        ..invalidate(revisionProvider);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(ok ? 'Animaciones a ${e == 1 ? '1x (normal)' : '${e.toString().replaceAll('.', ',')}x'}' : 'Falta el permiso de ADB'),
        ));
      }
    }

    if (compacto) {
      return TextButton(onPressed: () => fijar(1), child: const Text('Volver a 1x'));
    }
    return Wrap(spacing: 8, children: [
      FilledButton(onPressed: () => fijar(0.5), child: const Text('Aplicar 0,5x')),
      OutlinedButton(onPressed: () => fijar(1), child: const Text('Dejar en 1x')),
    ]);
  }
}

Future<void> mostrarGuiaAnimaciones(BuildContext context, WidgetRef ref) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Reducir las animaciones a mano', style: Theme.of(c).textTheme.titleMedium),
            const SizedBox(height: 12),
            const Text(
              '1. Si no tienes Opciones de desarrollador: Ajustes > Acerca del teléfono > toca 7 veces "Número de compilación".\n'
              '2. Entra en Ajustes > Sistema > Opciones de desarrollador.\n'
              '3. Busca "Escala de animación de ventana", "Escala de animación de transición" y '
              '"Escala de duración de animación" y pon las tres en 0,5x.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => ref.read(servicioRevisionProvider).abrirAjuste(AjusteSistema.desarrollador),
              icon: const Icon(Icons.open_in_new),
              label: const Text('Abrir Opciones de desarrollador'),
            ),
          ]),
        ),
      ),
    );

/// Tarjeta para el panel.
class TarjetaRevision extends ConsumerWidget {
  const TarjetaRevision({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final r = ref.watch(revisionProvider);
    final p = r.value?.puntuacion;
    return Tarjeta(
      titulo: 'Revisión del teléfono',
      icono: Icons.health_and_safety_outlined,
      alTocar: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RevisionPage())),
      accion: const Icon(Icons.chevron_right),
      child: Row(children: [
        if (p != null) ...[
          Text('$p', style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, color: colorPuntuacion(p))),
          Text(' / 100', style: t.textTheme.bodyMedium),
          const SizedBox(width: 16),
        ],
        Expanded(
          child: Text(
            switch (r) {
              AsyncData(:final value) when value.pendientes.isEmpty => 'Todo en orden.',
              AsyncData(:final value) => '${value.pendientes.length} recomendaciones para que funcione mejor.',
              AsyncError() => 'Toca para revisar tu teléfono.',
              _ => 'Revisando…',
            },
          ),
        ),
      ]),
    );
  }
}
