import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../domain/entidades.dart';
import '../providers.dart';

/// Apps sin usar en 30 días: el usuario marca las que quiere quitar y Optimo abre,
/// una por una, el diálogo de desinstalación de Android. Nunca desinstala por su cuenta.
class AppsSinUsoPage extends ConsumerStatefulWidget {
  const AppsSinUsoPage({super.key});

  @override
  ConsumerState<AppsSinUsoPage> createState() => _AppsSinUsoPageState();
}

class _AppsSinUsoPageState extends ConsumerState<AppsSinUsoPage> {
  final _sel = <String>{};
  int? _actual; // índice de la app que se está desinstalando
  int _total = 0;

  List<UsoApp> _apps() {
    final r = ref.watch(revisionProvider).value;
    return r?.hallazgos.where((h) => h.id == 'sinUso').firstOrNull?.apps ?? const [];
  }

  Future<void> _desinstalar(List<UsoApp> apps) async {
    final elegidas = apps.where((a) => _sel.contains(a.paquete)).toList();
    final servicio = ref.read(servicioAppsProvider);
    var hechas = 0, bytes = 0;
    setState(() => _total = elegidas.length);
    for (var i = 0; i < elegidas.length; i++) {
      if (!mounted) return;
      setState(() => _actual = i);
      final a = elegidas[i];
      if (await servicio.desinstalar(a.paquete)) {
        hechas++;
        bytes += a.bytesTotal ?? 0;
        _sel.remove(a.paquete);
      }
    }
    if (hechas > 0) {
      await ref.read(historialProvider.notifier).agregar(
            RegistroLimpieza(fecha: DateTime.now(), bytes: bytes, cantidad: hechas, origen: OrigenLimpieza.apps),
          );
    }
    ref
      ..invalidate(revisionProvider)
      ..invalidate(apps30DiasProvider)
      ..invalidate(almacenamientoProvider);
    if (!mounted) return;
    setState(() => _actual = null);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(hechas == 0
          ? 'No se desinstaló ninguna app.'
          : 'Desinstalaste $hechas ${hechas == 1 ? 'app' : 'apps'} y liberaste ${fmtBytes(bytes)}.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final apps = _apps();
    final elegidas = apps.where((a) => _sel.contains(a.paquete));
    final bytes = elegidas.fold<int>(0, (s, a) => s + (a.bytesTotal ?? 0));
    final todas = apps.isNotEmpty && _sel.length == apps.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Apps sin usar')),
      body: apps.isEmpty
          ? const Center(child: Text('No hay apps sin usar en los últimos 30 días.'))
          : Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: Text(
                  'No se abrieron en los últimos 30 días. Marca las que quieras quitar: Android te pedirá '
                  'confirmar cada una. Revisa bien las de bancos o trabajo antes de quitarlas.',
                  style: t.textTheme.bodySmall,
                ),
              ),
              CheckboxListTile(
                value: todas,
                onChanged: _actual != null
                    ? null
                    : (v) => setState(() => v == true ? _sel.addAll(apps.map((a) => a.paquete)) : _sel.clear()),
                title: Text('Seleccionar todas (${apps.length})'),
                controlAffinity: ListTileControlAffinity.leading,
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: apps.length,
                  itemBuilder: (_, i) {
                    final a = apps[i];
                    return CheckboxListTile(
                      value: _sel.contains(a.paquete),
                      onChanged: _actual != null
                          ? null
                          : (v) => setState(() => v == true ? _sel.add(a.paquete) : _sel.remove(a.paquete)),
                      secondary: a.icono == null
                          ? const Icon(Icons.android)
                          : Image.memory(Uint8List.fromList(a.icono!), width: 40, height: 40),
                      title: Text(a.nombre),
                      subtitle: Text([
                        if (a.bytesTotal != null) fmtBytes(a.bytesTotal!),
                        a.ultimoUso == null || a.ultimoUso!.millisecondsSinceEpoch == 0
                            ? 'sin uso registrado'
                            : 'último uso: ${fmtFecha(a.ultimoUso!)}',
                      ].join(' · ')),
                    );
                  },
                ),
              ),
              if (_sel.isNotEmpty || _actual != null)
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _actual != null ? null : () => _desinstalar(apps),
                        icon: const Icon(Icons.delete_outline),
                        label: Text(_actual != null
                            ? 'Desinstalando ${_actual! + 1} de $_total…'
                            : 'Desinstalar ${_sel.length} · ${fmtBytes(bytes)}'),
                      ),
                    ),
                  ),
                ),
            ]),
    );
  }
}
