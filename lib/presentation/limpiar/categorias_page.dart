import 'package:fl_chart/fl_chart.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../comun/permiso_medios.dart';
import '../comun/tarjeta.dart';
import '../providers.dart';

const coloresCategoria = {
  Categoria.fotos: Color(0xFF14B8A6),
  Categoria.videos: Color(0xFF34D399),
  Categoria.audio: Color(0xFF60A5FA),
  Categoria.documentos: Color(0xFFF59E0B),
  Categoria.descargas: Color(0xFFA78BFA),
};

const nombresCategoria = {
  Categoria.fotos: 'Fotos',
  Categoria.videos: 'Videos',
  Categoria.audio: 'Audio',
  Categoria.documentos: 'Documentos',
  Categoria.descargas: 'Descargas',
};

const iconosCategoria = {
  Categoria.fotos: Icons.image_outlined,
  Categoria.videos: Icons.movie_outlined,
  Categoria.audio: Icons.music_note_outlined,
  Categoria.documentos: Icons.description_outlined,
  Categoria.descargas: Icons.download_outlined,
};

/// Analizador de almacenamiento por categorías (MediaStore).
class CategoriasPage extends ConsumerWidget {
  const CategoriasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Por categorías')),
        body: const PermisoMedios(child: _Contenido()),
      );
}

class _Contenido extends ConsumerWidget {
  const _Contenido();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final cats = ref.watch(categoriasProvider);
    final alm = ref.watch(almacenamientoProvider).value;
    return switch (cats) {
      AsyncData(:final value) => RefreshIndicator(
          onRefresh: () => ref.refresh(categoriasProvider.future),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: () {
              // Descargas se superpone con las demás categorías: no entra en la suma del gráfico.
              final principales = value.where((c) => c.categoria != Categoria.descargas).toList();
              final suma = principales.fold<int>(0, (s, c) => s + c.bytes);
              final otros = alm == null ? 0 : (alm.usado - suma).clamp(0, alm.usado);
              final total = suma + otros;
              return [
                Tarjeta(
                  titulo: 'Distribución del espacio usado',
                  icono: Icons.donut_large,
                  child: Column(children: [
                    SizedBox(
                      height: 200,
                      child: total == 0
                          ? const Center(child: Text('Sin datos'))
                          : PieChart(
                              PieChartData(
                                sectionsSpace: 2,
                                centerSpaceRadius: 52,
                                sections: [
                                  for (final c in principales)
                                    if (c.bytes > 0)
                                      PieChartSectionData(
                                        value: c.bytes.toDouble(),
                                        color: coloresCategoria[c.categoria],
                                        radius: 34,
                                        showTitle: false,
                                      ),
                                  if (otros > 0)
                                    PieChartSectionData(
                                      value: otros.toDouble(),
                                      color: Paleta.pizarra,
                                      radius: 34,
                                      showTitle: false,
                                    ),
                                ],
                              ),
                              duration: const Duration(milliseconds: 600),
                              curve: Curves.easeOutCubic,
                            ),
                    ),
                    const SizedBox(height: 8),
                    if (alm != null)
                      Text('Apps, sistema y otros: ${fmtBytes(otros)}', style: t.textTheme.bodySmall),
                  ]),
                ),
                const SizedBox(height: 12),
                for (final c in value) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: coloresCategoria[c.categoria]!.withValues(alpha: 0.18),
                        child: Icon(iconosCategoria[c.categoria], color: coloresCategoria[c.categoria]),
                      ),
                      title: Text(nombresCategoria[c.categoria]!, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${c.cantidad} ${c.cantidad == 1 ? 'archivo' : 'archivos'}'
                        '${c.parcial ? ' · vista parcial' : ''}',
                      ),
                      trailing: Text(fmtBytes(c.bytes), style: t.textTheme.titleMedium),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (value.any((c) => c.parcial))
                  Text(
                    'Vista parcial: desde Android 11, una app solo ve documentos de otras apps si pide acceso a '
                    'todos los archivos. Optimo no lo pide para proteger tu privacidad, así que aquí se cuentan '
                    'solo los que puede ver. "Descargas" se superpone con las demás categorías.',
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
                  ),
              ];
            }(),
          ),
        ),
      AsyncError(:final error) => Center(child: Text('No se pudo analizar: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}
