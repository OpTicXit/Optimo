import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/ajustes.dart';
import '../../domain/entidades.dart';
import '../comun/lista_seleccion.dart';
import '../comun/permiso_medios.dart';
import '../providers.dart';

class GrandesPage extends ConsumerWidget {
  const GrandesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Archivos grandes')),
        body: const PermisoMedios(child: _Contenido()),
      );
}

class _Contenido extends ConsumerWidget {
  const _Contenido();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mb = ref.watch(ajustesProvider.select((a) => a.umbralGrandesMb));
    final lista = ref.watch(grandesProvider);
    final t = Theme.of(context);
    final selector = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Más de $mb MB', style: t.textTheme.titleSmall),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final o in Ajustes.opcionesMb)
              Padding(
                padding: const EdgeInsets.only(right: 8, top: 8),
                child: ChoiceChip(
                  label: Text(o >= 1000 ? '1 GB' : '$o MB'),
                  selected: o == mb,
                  onSelected: (_) => ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(umbralGrandesMb: o)),
                ),
              ),
          ]),
        ),
      ]),
    );
    return switch (lista) {
      AsyncData(:final value) when value.isEmpty => Column(children: [
          selector,
          const Expanded(child: Center(child: Text('No hay archivos de ese tamaño. 👍'))),
        ]),
      AsyncData(:final value) => ListaSeleccion(
          archivos: value,
          origen: OrigenLimpieza.archivosGrandes,
          encabezado: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            selector,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text(
                '${value.length} archivos · ${fmtBytes(value.fold<int>(0, (s, a) => s + a.tamano))} en total. '
                'Toca uno para verlo.',
                style: t.textTheme.bodySmall,
              ),
            ),
          ]),
        ),
      AsyncError(:final error) => Center(child: Text('No se pudo buscar: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
