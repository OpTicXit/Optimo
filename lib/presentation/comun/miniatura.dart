import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entidades.dart';
import '../providers.dart';

IconData iconoTipo(TipoMedio t) => switch (t) {
      TipoMedio.imagen => Icons.image_outlined,
      TipoMedio.video => Icons.movie_outlined,
      TipoMedio.audio => Icons.music_note_outlined,
      TipoMedio.documento => Icons.description_outlined,
      TipoMedio.otro => Icons.insert_drive_file_outlined,
    };

/// Miniatura de un archivo (o un ícono si no hay vista previa).
class Miniatura extends ConsumerWidget {
  const Miniatura(this.archivo, {super.key, this.lado = 56, this.radio = 12});
  final ArchivoMedio archivo;
  final double lado;
  final double radio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final visual = archivo.tipo == TipoMedio.imagen || archivo.tipo == TipoMedio.video;
    final fondo = Container(
      width: lado,
      height: lado,
      color: cs.surfaceContainerHigh,
      child: Icon(iconoTipo(archivo.tipo), color: cs.onSurfaceVariant, size: lado * 0.45),
    );
    Widget contenido = fondo;
    if (visual) {
      final px = (lado * MediaQuery.devicePixelRatioOf(context)).clamp(96, 512).round();
      final datos = ref.watch(miniaturaProvider((archivo.uri, px)));
      contenido = AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: switch (datos) {
          AsyncData(:final value?) => Image.memory(
              Uint8List.fromList(value),
              key: const ValueKey('img'),
              width: lado,
              height: lado,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              // decodificar al tamaño en pantalla ahorra memoria y tiempo en listas largas
              cacheWidth: px,
            ),
          _ => fondo,
        },
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(radio),
      child: Stack(
        children: [
          contenido,
          if (archivo.tipo == TipoMedio.video)
            const Positioned(
              right: 4,
              bottom: 4,
              child: Icon(Icons.play_circle_fill, color: Colors.white, size: 18, shadows: [Shadow(blurRadius: 4)]),
            ),
        ],
      ),
    );
  }
}
