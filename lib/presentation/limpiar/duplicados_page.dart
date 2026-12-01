import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/analizador.dart';
import '../../domain/logica/duplicados.dart';
import '../comun/borrado.dart';
import '../comun/miniatura.dart';
import '../comun/permiso_medios.dart';
import '../comun/vista_previa.dart';
import '../providers.dart';

class DuplicadosPage extends ConsumerWidget {
  const DuplicadosPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
        appBar: AppBar(title: const Text('Duplicadas y parecidas')),
        body: const PermisoMedios(child: _Contenido()),
      );
}

class _Contenido extends ConsumerWidget {
  const _Contenido();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final estado = ref.watch(analisisProvider);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 300),
      child: switch (estado) {
        AnalisisInactivo() => const _Inicio(key: ValueKey('inicio')),
        AnalisisEnCurso(:final progreso) => _Progreso(progreso, key: const ValueKey('progreso')),
        AnalisisListo(:final resultado) => _Resultado(resultado, key: const ValueKey('resultado')),
        AnalisisError(:final mensaje) => Center(
            key: const ValueKey('error'),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text('No se pudo terminar el análisis: $mensaje', textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => ref.read(analisisProvider.notifier).iniciar(),
                  child: const Text('Reintentar'),
                ),
              ]),
            ),
          ),
      },
    );
  }
}

class _Inicio extends ConsumerWidget {
  const _Inicio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final sens = ref.watch(ajustesProvider.select((a) => a.sensibilidad));
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Icon(Icons.collections_outlined, size: 72, color: t.colorScheme.primary),
        const SizedBox(height: 16),
        Text('Encuentra fotos repetidas', textAlign: TextAlign.center, style: t.textTheme.titleLarge),
        const SizedBox(height: 12),
        const Text(
          '• Duplicadas: copias idénticas del mismo archivo (se comparan byte a byte con una huella SHA-256).\n'
          '• Parecidas: fotos casi iguales, como ráfagas o la misma foto reenviada (hash perceptual dHash).\n\n'
          'El análisis corre en segundo plano y solo en tu teléfono. Con muchas fotos puede tardar unos minutos.',
        ),
        const SizedBox(height: 20),
        Text('Sensibilidad para "parecidas"', style: t.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 4, label: Text('Estricta')),
            ButtonSegment(value: 6, label: Text('Normal')),
            ButtonSegment(value: 10, label: Text('Amplia')),
          ],
          selected: {sens},
          onSelectionChanged: (s) => ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(sensibilidad: s.first)),
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => ref.read(analisisProvider.notifier).iniciar(),
          icon: const Icon(Icons.search),
          label: const Text('Analizar fotos'),
        ),
      ],
    );
  }
}

class _Progreso extends ConsumerWidget {
  const _Progreso(this.p, {super.key});
  final ProgresoAnalisis? p;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final fase = switch (p?.fase) {
      null => 'Leyendo la lista de fotos…',
      FaseAnalisis.exactos => 'Buscando copias exactas',
      FaseAnalisis.parecidas => 'Comparando fotos parecidas',
      FaseAnalisis.listo => 'Terminando…',
    };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          SizedBox(
            width: 140,
            height: 140,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: p?.fraccion ?? 0),
              duration: const Duration(milliseconds: 250),
              builder: (_, v, _) => CircularProgressIndicator(
                value: p == null ? null : v,
                strokeWidth: 10,
                backgroundColor: t.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          const SizedBox(height: 24),
          Text(fase, style: t.textTheme.titleMedium),
          if (p != null && p!.total > 0) Text('${p!.hechos} de ${p!.total}'),
          const SizedBox(height: 8),
          Text('Puedes salir de esta pantalla: el análisis sigue.', style: t.textTheme.bodySmall),
          const SizedBox(height: 16),
          TextButton(onPressed: () => ref.read(analisisProvider.notifier).cancelar(), child: const Text('Cancelar')),
        ]),
      ),
    );
  }
}

class _Resultado extends ConsumerStatefulWidget {
  const _Resultado(this.r, {super.key});
  final ResultadoDuplicados r;

  @override
  ConsumerState<_Resultado> createState() => _ResultadoState();
}

class _ResultadoState extends ConsumerState<_Resultado> {
  late Set<ArchivoMedio> _sel = _preseleccion();
  bool _borrando = false;

  /// En duplicados exactos se preseleccionan las copias; en parecidas, nada (decide el usuario).
  Set<ArchivoMedio> _preseleccion() => {
        for (final g in widget.r.exactos) ...g.archivos.where((a) => a != g.conservar),
      };

  @override
  void didUpdateWidget(_Resultado old) {
    super.didUpdateWidget(old);
    final vivos = {
      for (final g in [...widget.r.exactos, ...widget.r.parecidas]) ...g.archivos,
    };
    _sel = _sel.intersection(vivos);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final t = Theme.of(context);
    final bytes = _sel.fold<int>(0, (s, a) => s + a.tamano);
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        TabBar(tabs: [
          Tab(text: 'Duplicadas (${r.exactos.length})'),
          Tab(text: 'Parecidas (${r.parecidas.length})'),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Row(children: [
            Expanded(
              child: Text(
                '${r.analizadas} fotos analizadas · puedes liberar ${fmtBytes(r.bytesRecuperablesExactos)} en duplicadas.',
                style: t.textTheme.bodySmall,
              ),
            ),
            TextButton(onPressed: () => ref.read(analisisProvider.notifier).iniciar(), child: const Text('Repetir')),
          ]),
        ),
        Expanded(
          child: TabBarView(children: [
            _ListaGrupos(grupos: r.exactos, sel: _sel, alCambiar: () => setState(() {}), vacio: 'No hay fotos duplicadas. 👍'),
            _ListaGrupos(
              grupos: r.parecidas,
              sel: _sel,
              alCambiar: () => setState(() {}),
              vacio: 'No encontramos fotos parecidas.',
              nota: 'Marca las que quieras borrar. La estrella indica la de mejor resolución.',
            ),
          ]),
        ),
        if (_sel.isNotEmpty)
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _borrando
                      ? null
                      : () async {
                          setState(() => _borrando = true);
                          final exactas = {for (final g in r.exactos) ...g.archivos};
                          final lista = _sel.toList();
                          final origen = lista.every(exactas.contains) ? OrigenLimpieza.duplicados : OrigenLimpieza.parecidas;
                          final b = await borrarConConfirmacion(context, ref, lista, origen);
                          if (mounted) {
                            setState(() {
                              _borrando = false;
                              _sel.removeAll(b);
                            });
                          }
                        },
                  icon: const Icon(Icons.delete_outline),
                  label: Text('Borrar ${_sel.length} · ${fmtBytes(bytes)}'),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

class _ListaGrupos extends StatelessWidget {
  const _ListaGrupos({required this.grupos, required this.sel, required this.alCambiar, required this.vacio, this.nota});
  final List<GrupoDuplicados> grupos;
  final Set<ArchivoMedio> sel;
  final VoidCallback alCambiar;
  final String vacio;
  final String? nota;

  @override
  Widget build(BuildContext context) {
    if (grupos.isEmpty) return Center(child: Text(vacio));
    final t = Theme.of(context);
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: grupos.length + (nota == null ? 0 : 1),
      itemBuilder: (c, i) {
        if (nota != null && i == 0) {
          return Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 8), child: Text(nota!, style: t.textTheme.bodySmall));
        }
        final g = grupos[i - (nota == null ? 0 : 1)];
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${g.archivos.length} fotos · ${fmtBytes(g.archivos.fold<int>(0, (s, a) => s + a.tamano))}',
                  style: t.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in g.archivos)
                  _Celda(
                    archivo: a,
                    conservar: a == g.conservar,
                    marcado: sel.contains(a),
                    alTocar: () {
                      sel.contains(a) ? sel.remove(a) : sel.add(a);
                      alCambiar();
                    },
                  ),
              ]),
            ]),
          ),
        );
      },
    );
  }
}

class _Celda extends StatelessWidget {
  const _Celda({required this.archivo, required this.conservar, required this.marcado, required this.alTocar});
  final ArchivoMedio archivo;
  final bool conservar, marcado;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: alTocar,
      onLongPress: () => mostrarVistaPrevia(context, archivo),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: marcado ? cs.error : Colors.transparent, width: 2),
        ),
        child: Stack(children: [
          Opacity(opacity: marcado ? 0.55 : 1, child: Miniatura(archivo, lado: 92)),
          Positioned(
            top: 4,
            right: 4,
            child: Icon(
              marcado ? Icons.delete : (conservar ? Icons.star : Icons.circle_outlined),
              size: 20,
              color: marcado ? cs.error : (conservar ? Colors.amber : Colors.white),
              shadows: const [Shadow(blurRadius: 4)],
            ),
          ),
          Positioned(
            left: 4,
            bottom: 4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
              decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(6)),
              child: Text(fmtBytes(archivo.tamano), style: const TextStyle(color: Colors.white, fontSize: 10)),
            ),
          ),
        ]),
      ),
    );
  }
}
