import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import '../providers.dart';

/// Borra archivos con la confirmación del sistema y lo registra en el historial.
///
/// Android 11+: el sistema muestra su diálogo (MediaStore.createDeleteRequest).
/// Android 7-10: no existe ese diálogo, así que Optimo pide confirmación primero.
Future<List<ArchivoMedio>> borrarConConfirmacion(
  BuildContext context,
  WidgetRef ref,
  List<ArchivoMedio> archivos,
  OrigenLimpieza origen,
) async {
  if (archivos.isEmpty) return const [];
  final bytes = archivos.fold<int>(0, (s, a) => s + a.tamano);
  final info = await ref.read(infoProvider.future).catchError((_) => const InfoDispositivo(
        fabricante: '', modelo: '', android: '', sdk: 99, abi: '', pantalla: ''));
  if (info.sdk < 30) {
    if (!context.mounted) return const [];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('¿Borrar ${archivos.length} ${archivos.length == 1 ? 'archivo' : 'archivos'}?'),
        content: Text('Se liberarán ${fmtBytes(bytes)}. Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true) return const [];
  }
  List<ArchivoMedio> borrados;
  try {
    borrados = await ref.read(servicioMediosProvider).borrar(archivos);
  } on PlatformException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo borrar: ${e.message}')));
    }
    return const [];
  }
  if (borrados.isEmpty) return const [];
  final liberado = borrados.fold<int>(0, (s, a) => s + a.tamano);
  await ref.read(historialProvider.notifier).agregar(
        RegistroLimpieza(fecha: DateTime.now(), bytes: liberado, cantidad: borrados.length, origen: origen),
      );
  ref
    ..invalidate(almacenamientoProvider)
    ..invalidate(categoriasProvider)
    ..invalidate(grandesProvider)
    ..invalidate(capturasProvider)
    ..invalidate(videosAntiguosProvider)
    ..invalidate(whatsappProvider);
  ref.read(analisisProvider.notifier).quitar(borrados);
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Liberaste ${fmtBytes(liberado)} (${borrados.length} ${borrados.length == 1 ? 'archivo' : 'archivos'})')),
    );
  }
  return borrados;
}
