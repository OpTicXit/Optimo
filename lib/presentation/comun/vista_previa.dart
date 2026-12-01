import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import '../providers.dart';
import 'miniatura.dart';

/// Hoja inferior con una vista previa grande y los datos del archivo.
Future<void> mostrarVistaPrevia(BuildContext context, ArchivoMedio a) => showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (c) => Consumer(
        builder: (c, ref, _) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: Miniatura(a, lado: MediaQuery.sizeOf(c).width * 0.7, radio: 18)),
                const SizedBox(height: 16),
                Text(a.nombre, style: Theme.of(c).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text([
                  fmtBytes(a.tamano),
                  fmtFecha(a.fecha),
                  if (a.ancho != null && a.alto != null && a.ancho! > 0) '${a.ancho} × ${a.alto}',
                  if (a.carpeta != null) a.carpeta!,
                ].join(' · ')),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => ref.read(servicioMediosProvider).abrir(a),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Abrir con otra app'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
