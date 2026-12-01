import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import 'borrado.dart';
import 'miniatura.dart';
import 'vista_previa.dart';

/// Lista de archivos con casillas y un botón para borrar lo seleccionado.
class ListaSeleccion extends ConsumerStatefulWidget {
  const ListaSeleccion({
    super.key,
    required this.archivos,
    required this.origen,
    this.encabezado,
    this.seleccionarTodo = false,
    this.alBorrar,
  });

  final List<ArchivoMedio> archivos;
  final OrigenLimpieza origen;
  final Widget? encabezado;
  final bool seleccionarTodo;
  final VoidCallback? alBorrar;

  @override
  ConsumerState<ListaSeleccion> createState() => _ListaSeleccionState();
}

class _ListaSeleccionState extends ConsumerState<ListaSeleccion> {
  late Set<ArchivoMedio> _sel = widget.seleccionarTodo ? widget.archivos.toSet() : {};
  bool _borrando = false;

  @override
  void didUpdateWidget(ListaSeleccion old) {
    super.didUpdateWidget(old);
    _sel = _sel.intersection(widget.archivos.toSet());
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final bytes = _sel.fold<int>(0, (s, a) => s + a.tamano);
    final todos = _sel.length == widget.archivos.length && widget.archivos.isNotEmpty;
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: widget.archivos.length + 2,
            itemBuilder: (c, i) {
              if (i == 0) return widget.encabezado ?? const SizedBox.shrink();
              if (i == 1) {
                return CheckboxListTile(
                  value: todos,
                  onChanged: (v) => setState(() => _sel = v == true ? widget.archivos.toSet() : {}),
                  title: Text('Seleccionar todo (${widget.archivos.length})'),
                  controlAffinity: ListTileControlAffinity.leading,
                );
              }
              final a = widget.archivos[i - 2];
              final marcado = _sel.contains(a);
              return ListTile(
                key: ValueKey(a.uri),
                onTap: () => mostrarVistaPrevia(context, a),
                leading: Hero(tag: a.uri, child: Miniatura(a)),
                title: Text(a.nombre, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text('${fmtBytes(a.tamano)} · ${fmtFecha(a.fecha)}'),
                trailing: Checkbox(
                  value: marcado,
                  onChanged: (v) => setState(() => v == true ? _sel.add(a) : _sel.remove(a)),
                ),
              );
            },
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: _sel.isEmpty
              ? const SizedBox(width: double.infinity)
              : SafeArea(
                  top: false,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    decoration: BoxDecoration(
                      color: t.colorScheme.surfaceContainerLow,
                      border: Border(top: BorderSide(color: t.colorScheme.outlineVariant)),
                    ),
                    child: FilledButton.icon(
                      onPressed: _borrando
                          ? null
                          : () async {
                              setState(() => _borrando = true);
                              final b = await borrarConConfirmacion(context, ref, _sel.toList(), widget.origen);
                              if (!mounted) return;
                              setState(() {
                                _borrando = false;
                                _sel.removeAll(b);
                              });
                              if (b.isNotEmpty) widget.alBorrar?.call();
                            },
                      icon: const Icon(Icons.delete_outline),
                      label: Text('Borrar ${_sel.length} · ${fmtBytes(bytes)}'),
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
