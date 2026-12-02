import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../providers.dart';

/// Consejo del modo guiado. No ocupa espacio si el modo guiado está apagado.
class ConsejoGuiado extends ConsumerStatefulWidget {
  const ConsejoGuiado(this.texto, {super.key, this.icono = Icons.lightbulb_outline});
  final String texto;
  final IconData icono;

  @override
  ConsumerState<ConsejoGuiado> createState() => _ConsejoGuiadoState();
}

class _ConsejoGuiadoState extends ConsumerState<ConsejoGuiado> {
  bool _cerrado = false;

  @override
  Widget build(BuildContext context) {
    final guiado = ref.watch(ajustesProvider.select((a) => a.modoGuiado));
    if (!guiado || _cerrado) return const SizedBox.shrink();
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
        decoration: BoxDecoration(
          color: cs.secondaryContainer,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: cs.secondary.withValues(alpha: 0.4)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(widget.icono, color: cs.secondary),
          const SizedBox(width: 10),
          Expanded(child: Text(widget.texto)),
          IconButton(
            tooltip: 'Ocultar consejo',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
            onPressed: () => setState(() => _cerrado = true),
          ),
        ]),
      ),
    );
  }
}
