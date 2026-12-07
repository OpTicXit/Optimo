import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/whatsapp.dart';
import '../comun/lista_seleccion.dart';
import '../comun/permiso_medios.dart';
import '../providers.dart';

const _iconosWa = {
  CategoriaWa.imagenes: Icons.image_outlined,
  CategoriaWa.videos: Icons.videocam_outlined,
  CategoriaWa.notasVoz: Icons.mic_none,
  CategoriaWa.audios: Icons.music_note_outlined,
  CategoriaWa.gifs: Icons.gif_box_outlined,
  CategoriaWa.stickers: Icons.emoji_emotions_outlined,
  CategoriaWa.otros: Icons.insert_drive_file_outlined,
};

/// Limpieza de WhatsApp por tipo, antigüedad y lo que enviaste tú.
class WhatsappPage extends StatelessWidget {
  const WhatsappPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('WhatsApp')),
        body: const PermisoMedios(child: _Resumen()),
      );
}

class _Resumen extends ConsumerWidget {
  const _Resumen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final nota = Card(
      margin: const EdgeInsets.only(top: 16),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Bueno saber', style: t.textTheme.titleSmall),
          const SizedBox(height: 6),
          Text('• Se borra el archivo del teléfono; los mensajes y chats quedan.', style: secundario),
          Text('• "Enviados por ti" son copias: casi siempre el original sigue en tu galería.', style: secundario),
          Text('• No se puede separar por chat: WhatsApp no deja ver esa información a otras apps.', style: secundario),
          Text('• Para borrar por chat usa WhatsApp: Ajustes → Almacenamiento y datos → Administrar almacenamiento.',
              style: secundario),
        ]),
      ),
    );
    return switch (ref.watch(whatsappProvider)) {
      AsyncData(value: final l) when l.isEmpty => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('No encontramos archivos de WhatsApp. 👍'),
          nota,
        ]),
      AsyncData(value: final l) => Builder(builder: (_) {
          final resumen = resumirWa(l);
          final total = l.fold<int>(0, (s, a) => s + a.tamano);
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
            Text(fmtBytes(total), style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            Text('${l.length} archivos de WhatsApp en tu teléfono', style: secundario),
            const SizedBox(height: 8),
            for (final r in resumen)
              Card(
                margin: const EdgeInsets.only(top: 8),
                child: ListTile(
                  leading: Icon(_iconosWa[r.categoria], color: t.colorScheme.primary),
                  title: Text(nombresWa[r.categoria]!, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    r.bytesEnviados > 0
                        ? '${r.cantidad} archivos · ${fmtBytes(r.bytesEnviados)} enviados por ti'
                        : '${r.cantidad} ${r.cantidad == 1 ? 'archivo' : 'archivos'}',
                    style: secundario,
                  ),
                  trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(fmtBytes(r.bytes), style: t.textTheme.titleSmall),
                    const Icon(Icons.chevron_right),
                  ]),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(builder: (_) => CategoriaWaPage(categoria: r.categoria)),
                  ),
                ),
              ),
            nota,
          ]);
        }),
      AsyncError(:final error) => Center(child: Text('No se pudo buscar: $error')),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

enum _Filtro { todos, enviados, antiguos }

class CategoriaWaPage extends ConsumerStatefulWidget {
  const CategoriaWaPage({super.key, required this.categoria});
  final CategoriaWa categoria;

  @override
  ConsumerState<CategoriaWaPage> createState() => _CategoriaWaPageState();
}

class _CategoriaWaPageState extends ConsumerState<CategoriaWaPage> {
  var _filtro = _Filtro.todos;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final todos = ref.watch(whatsappProvider).value ?? const <ArchivoMedio>[];
    final archivos = filtrarWa(
      todos,
      widget.categoria,
      soloEnviados: _filtro == _Filtro.enviados,
      antesDe: _filtro == _Filtro.antiguos ? DateTime.now().subtract(const Duration(days: 90)) : null,
    );
    final filtros = Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Wrap(spacing: 8, children: [
        for (final (f, texto) in const [(_Filtro.todos, 'Todos'), (_Filtro.enviados, 'Enviados por ti'), (_Filtro.antiguos, 'Más de 3 meses')])
          ChoiceChip(label: Text(texto), selected: _filtro == f, onSelected: (_) => setState(() => _filtro = f)),
      ]),
    );
    return Scaffold(
      appBar: AppBar(title: Text('WhatsApp · ${nombresWa[widget.categoria]}')),
      body: archivos.isEmpty
          ? Column(children: [filtros, const Expanded(child: Center(child: Text('No hay nada aquí. 👍')))])
          : ListaSeleccion(
              key: ValueKey(_filtro),
              archivos: archivos,
              origen: OrigenLimpieza.whatsapp,
              seleccionarTodo: _filtro == _Filtro.enviados,
              encabezado: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                filtros,
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Text(
                    '${archivos.length} archivos · ${fmtBytes(archivos.fold<int>(0, (s, a) => s + a.tamano))}. Toca uno para verlo.',
                    style: t.textTheme.bodySmall,
                  ),
                ),
              ]),
            ),
    );
  }
}
