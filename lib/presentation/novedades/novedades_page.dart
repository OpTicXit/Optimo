import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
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

/// Buscar actualizaciones: Google Play (en la app), actualizador de GitHub o página de versiones.
Future<void> buscarActualizaciones(BuildContext context, WidgetRef ref) async {
  final servicio = ref.read(servicioActualizacionesProvider);
  final mensajero = ScaffoldMessenger.of(context);
  mensajero.showSnackBar(const SnackBar(content: Text('Buscando actualizaciones…'), duration: Duration(seconds: 1)));
  ref.invalidate(actualizacionProvider);
  final EstadoActualizacion e = await ref.read(actualizacionProvider.future);
  if (!context.mounted) return;
  mensajero.hideCurrentSnackBar(); // quitar "Buscando…" antes de mostrar el resultado
  switch (e.via) {
    case OrigenActualizacion.play:
      if (e.disponible) {
        await servicio.actualizar();
      } else {
        mensajero.showSnackBar(const SnackBar(content: Text('Tienes la versión más reciente.')));
      }
    case OrigenActualizacion.github:
      if (!e.disponible) {
        mensajero.showSnackBar(SnackBar(
          content: Text(e.version == null
              ? 'No se pudo consultar GitHub. Revisa tu conexión.'
              : 'Tienes la versión más reciente.'),
        ));
        return;
      }
      await _ofrecerActualizacionGithub(context, servicio, e);
    case OrigenActualizacion.ninguno:
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Versión de prueba'),
          content: const Text(
            'Esta copia de Optimo no se instaló desde Google Play. Descarga la versión nueva desde la página de versiones.',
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
}

Future<void> _ofrecerActualizacionGithub(BuildContext context, ServicioActualizaciones servicio, EstadoActualizacion e) async {
  final aceptar = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text('Optimo ${e.version} disponible'),
      content: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if ((e.tamano ?? 0) > 0) Text('Descarga: ${fmtBytes(e.tamano!)}', style: Theme.of(c).textTheme.bodySmall),
          if ((e.notas ?? '').isNotEmpty) ...[const SizedBox(height: 8), Text(e.notas!)],
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Más tarde')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Descargar e instalar')),
      ],
    ),
  );
  if (aceptar != true || !context.mounted) return;
  final progreso = ValueNotifier<double>(0);
  final dialogo = showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (c) => AlertDialog(
      title: const Text('Descargando actualización'),
      content: ValueListenableBuilder<double>(
        valueListenable: progreso,
        builder: (_, v, _) => Column(mainAxisSize: MainAxisSize.min, children: [
          LinearProgressIndicator(value: v == 0 ? null : v),
          const SizedBox(height: 8),
          Text('${(v * 100).round()} %'),
        ]),
      ),
    ),
  );
  final r = await servicio.descargarEInstalar(e, progreso: (v) => progreso.value = v);
  if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
  await dialogo;
  if (!context.mounted) return;
  final (titulo, texto) = switch (r) {
    ResultadoInstalacion.iniciada => (
        'Instalando',
        'Android te pedirá confirmar la instalación. Tus datos se conservan. Al abrir Optimo verás las novedades.',
      ),
    ResultadoInstalacion.faltaPermiso => (
        'Falta un permiso',
        'Activa "Permitir desde esta fuente" para Optimo en la pantalla que se abrió y vuelve a tocar "Buscar actualizaciones".',
      ),
    ResultadoInstalacion.firmaDistinta => (
        'Firma distinta',
        'Esta versión está firmada con otra clave, así que Android no la instalaría encima. Desinstala Optimo e instala '
            'la nueva desde la página de versiones. Las próximas actualizaciones se instalarán encima.',
      ),
    ResultadoInstalacion.error => ('No se pudo actualizar', 'Revisa tu conexión e inténtalo de nuevo.'),
  };
  await showDialog<void>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: Text(texto),
      actions: [
        if (r == ResultadoInstalacion.firmaDistinta)
          TextButton(
            onPressed: () {
              Navigator.pop(c);
              servicio.abrirPaginaVersiones();
            },
            child: const Text('Abrir versiones'),
          ),
        FilledButton(onPressed: () => Navigator.pop(c), child: const Text('Entendido')),
      ],
    ),
  );
}
