import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../comun/tarjeta.dart';
import '../guiado/consejo.dart';
import '../providers.dart';
import 'categorias_page.dart';
import 'duplicados_page.dart';
import 'grandes_page.dart';
import 'meses_page.dart';
import 'whatsapp_page.dart';
import '../sistema/sistema_page.dart';
import '../mantenimiento/mantenimiento_page.dart';

class _Herramienta {
  const _Herramienta(this.icono, this.titulo, this.descripcion, this.pagina);
  final IconData icono;
  final String titulo;
  final String descripcion;
  final Widget pagina;
}

/// Herramientas de limpieza. Nada se borra sin que el usuario lo confirme.
class LimpiarPage extends ConsumerWidget {
  const LimpiarPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(ajustesProvider);
    final herramientas = [
      const _Herramienta(Icons.build_circle_outlined, 'Mantenimiento completo',
          'Analiza todo el teléfono, aplica lo recomendado y mide el antes y el después.', MantenimientoPage()),
      const _Herramienta(Icons.tune, 'Ajustes del sistema (Shizuku)',
          'Perfiles para juegos, uso diario y ahorro; modo de juego, red y pantalla.', SistemaPage()),
      const _Herramienta(Icons.donut_large, 'Almacenamiento por categorías',
          'Cuánto ocupan tus fotos, videos, audio, documentos y descargas.', CategoriasPage()),
      _Herramienta(Icons.file_present_outlined, 'Archivos grandes',
          'Archivos de más de ${a.umbralGrandesMb} MB, del más pesado al más liviano.', const GrandesPage()),
      const _Herramienta(Icons.collections_outlined, 'Fotos duplicadas y parecidas',
          'Copias exactas y fotos casi iguales (ráfagas, repetidas).', DuplicadosPage()),
      const _Herramienta(Icons.forum_outlined, 'WhatsApp',
          'Fotos, videos y audios por tipo; lo que enviaste y lo más antiguo.', WhatsappPage()),
      const _Herramienta(Icons.screenshot_outlined, 'Capturas de pantalla',
          'Agrupadas por mes, para revisar las que ya no necesitas.', MesesPage.capturas()),
      _Herramienta(Icons.video_library_outlined, 'Videos antiguos',
          'Videos de hace más de ${a.mesesVideos} meses, agrupados por mes.', const MesesPage.videos()),
    ];
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Limpiar')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Text(
            'Revisa y decide tú. Optimo te muestra lo que ocupa espacio; Android te pide confirmar antes de borrar.',
            style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          const ConsejoGuiado('¿No sabes por dónde empezar? "Mantenimiento completo" lo revisa todo y te dice qué hacer.'),
          const SizedBox(height: 12),
          for (final (i, h) in herramientas.indexed) ...[
            Entrada(
              indice: i,
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: t.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Icon(h.icono, color: t.colorScheme.onPrimaryContainer),
                  ),
                  title: Text(h.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(h.descripcion),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => h.pagina)),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
