import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/logica/novedades.dart';
import '../../domain/servicios.dart';
import '../providers.dart';

/// Pantalla que aparece después de actualizar: número de versión y novedades.
class NovedadesPage extends ConsumerWidget {
  const NovedadesPage({super.key, this.solo});

  /// Si se indica, muestra solo estas entradas (las nuevas desde la última versión vista).
  final List<Novedad>? solo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final version = ref.watch(versionProvider).value;
    final todas = ref.watch(novedadesProvider).value ?? const <Novedad>[];
    final lista = solo ?? todas;
    return Scaffold(
      appBar: AppBar(title: const Text('Novedades')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Icon(Icons.celebration_outlined, size: 64, color: t.colorScheme.primary),
          const SizedBox(height: 12),
          Text(
            version == null ? 'Optimo' : 'Optimo ${version.$1}',
            textAlign: TextAlign.center,
            style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
          ),
          if (version != null)
            Text('Compilación ${version.$2}', textAlign: TextAlign.center, style: t.textTheme.bodySmall),
          const SizedBox(height: 20),
          for (final n in lista) ...[
            Text('Versión ${n.version}${n.fecha.isEmpty ? '' : ' · ${n.fecha}'}',
                style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            for (final c in n.cambios)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(Icons.check_circle_outline, size: 18, color: t.colorScheme.secondary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(c)),
                ]),
              ),
            const SizedBox(height: 16),
          ],
          if (solo != null)
            FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Entendido')),
        ],
      ),
    );
  }
}

/// Buscar actualizaciones: Google Play (en la app) o página de versiones (APK de prueba).
Future<void> buscarActualizaciones(BuildContext context, WidgetRef ref) async {
  final servicio = ref.read(servicioActualizacionesProvider);
  final mensajero = ScaffoldMessenger.of(context);
  mensajero.showSnackBar(const SnackBar(content: Text('Buscando actualizaciones…'), duration: Duration(seconds: 1)));
  ref.invalidate(actualizacionProvider);
  final EstadoActualizacion e = await ref.read(actualizacionProvider.future);
  if (!context.mounted) return;
  if (e.desdePlay) {
    if (e.disponible) {
      await servicio.actualizar();
    } else {
      mensajero.showSnackBar(const SnackBar(content: Text('Tienes la versión más reciente.')));
    }
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Versión de prueba'),
      content: const Text(
        'Esta copia de Optimo no se instaló desde Google Play. Como Optimo no usa internet, las versiones de prueba '
        'se actualizan descargando el APK nuevo desde la página de versiones.',
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cerrar')),
        FilledButton(
          onPressed: () {
            Navigator.pop(c);
            servicio.abrirPaginaVersiones();
          },
          child: const Text('Abrir versiones'),
        ),
      ],
    ),
  );
}
