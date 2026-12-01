import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/servicios.dart';
import '../providers.dart';

/// Muestra `child` solo si hay permiso de leer medios; si no, explica por qué se pide.
class PermisoMedios extends ConsumerStatefulWidget {
  const PermisoMedios({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PermisoMedios> createState() => _PermisoMediosState();
}

class _PermisoMediosState extends ConsumerState<PermisoMedios> with WidgetsBindingObserver {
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
    // al volver de Ajustes del sistema
    if (s == AppLifecycleState.resumed) ref.read(permisoMediosProvider.notifier).revisar();
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(permisoMediosProvider);
    return switch (estado) {
      AsyncData(value: EstadoPermiso.concedido) => widget.child,
      AsyncData(value: EstadoPermiso.parcial) => Column(
          children: [
            MaterialBanner(
              content: const Text(
                'Solo compartiste algunas fotos y videos con Optimo, así que el análisis será parcial.',
              ),
              leading: const Icon(Icons.info_outline),
              actions: [
                TextButton(
                  onPressed: () => ref.read(permisoMediosProvider.notifier).pedir(),
                  child: const Text('Permitir todo'),
                ),
              ],
            ),
            Expanded(child: widget.child),
          ],
        ),
      AsyncData(:final value) => _Explicacion(bloqueado: value == EstadoPermiso.bloqueado),
      AsyncError(:final error) => Center(child: Text('No se pudo revisar el permiso: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

class _Explicacion extends ConsumerWidget {
  const _Explicacion({required this.bloqueado});
  final bool bloqueado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.photo_library_outlined, size: 72, color: t.colorScheme.primary),
        const SizedBox(height: 16),
        Text('Permiso para leer tus fotos, videos y audio',
            textAlign: TextAlign.center, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        const _Punto(Icons.search, 'Lo usamos para encontrar archivos grandes, duplicados, capturas y videos antiguos.'),
        const _Punto(Icons.phone_android, 'El análisis se hace solo en tu teléfono. Optimo no tiene internet ni servidores.'),
        const _Punto(Icons.delete_outline,
            'Nunca borramos nada por nuestra cuenta: Android te mostrará su propio diálogo para confirmar.'),
        const _Punto(Icons.folder_off_outlined,
            'No pedimos acceso a todos tus archivos. Por eso, en Android 11 o superior, no vemos documentos de otras apps.'),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => ref.read(permisoMediosProvider.notifier).pedir(),
          icon: Icon(bloqueado ? Icons.settings : Icons.check),
          label: Text(bloqueado ? 'Abrir Ajustes para dar permiso' : 'Dar permiso'),
        ),
        if (bloqueado) ...[
          const SizedBox(height: 8),
          Text('Antes rechazaste el permiso. Puedes activarlo en Ajustes > Permisos > Fotos y videos.',
              textAlign: TextAlign.center, style: t.textTheme.bodySmall),
        ],
      ],
    );
  }
}

class _Punto extends StatelessWidget {
  const _Punto(this.icono, this.texto);
  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icono, size: 20, color: Theme.of(context).colorScheme.secondary),
          const SizedBox(width: 12),
          Expanded(child: Text(texto)),
        ]),
      );
}
