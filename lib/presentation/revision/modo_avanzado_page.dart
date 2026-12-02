import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../../domain/servicios.dart';
import '../providers.dart';
import '../sistema/sistema_page.dart';

const comandoAdb = 'adb shell pm grant com.opticxit.optimo android.permission.WRITE_SECURE_SETTINGS';
const comandoRevocar = 'adb shell pm revoke com.opticxit.optimo android.permission.WRITE_SECURE_SETTINGS';

/// Guía del modo avanzado: conceder WRITE_SECURE_SETTINGS desde una PC para cambiar las animaciones.
class ModoAvanzadoPage extends ConsumerStatefulWidget {
  const ModoAvanzadoPage({super.key});

  @override
  ConsumerState<ModoAvanzadoPage> createState() => _ModoAvanzadoPageState();
}

class _ModoAvanzadoPageState extends ConsumerState<ModoAvanzadoPage> with WidgetsBindingObserver {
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
    if (s == AppLifecycleState.resumed) {
      ref
        ..invalidate(estadoSistemaProvider)
        ..invalidate(shizukuProvider);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final s = ref.watch(estadoSistemaProvider);
    final activo = s.value?.puedeEscribir ?? false;
    final escala = s.value?.escalaAnimacion ?? 1;
    return Scaffold(
      appBar: AppBar(title: const Text('Modo avanzado (ADB)')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: activo ? t.colorScheme.secondaryContainer : null,
            child: ListTile(
              leading: Icon(activo ? Icons.verified : Icons.lock_outline, color: activo ? Paleta.menta : null),
              title: Text(activo ? 'Modo avanzado activo' : 'Modo avanzado inactivo'),
              subtitle: Text(activo
                  ? 'Optimo puede cambiar la velocidad de las animaciones del sistema.'
                  : 'Sigue los pasos de abajo una sola vez.'),
              trailing: IconButton(
                tooltip: 'Comprobar',
                icon: const Icon(Icons.refresh),
                onPressed: () => ref
                  ..invalidate(estadoSistemaProvider)
                  ..invalidate(shizukuProvider),
              ),
            ),
          ),
          const SizedBox(height: 16),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.tune),
            title: const Text('Más ajustes del sistema'),
            subtitle: const Text('Perfiles para juegos, uso diario y ahorro; modo de juego, red y pantalla (con Shizuku).'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SistemaPage())),
          ),
          const SizedBox(height: 12),
          if (activo) ...[
            Text('Velocidad de las animaciones', style: t.textTheme.titleMedium),
            const SizedBox(height: 8),
            SegmentedButton<double>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Sin animación')),
                ButtonSegment(value: 0.5, label: Text('0,5x')),
                ButtonSegment(value: 1, label: Text('1x normal')),
              ],
              selected: {if (escala == 0 || escala == 0.5 || escala == 1) escala},
              emptySelectionAllowed: true,
              onSelectionChanged: (sel) async {
                if (sel.isEmpty) return;
                await ref.read(servicioRevisionProvider).fijarAnimaciones(sel.first);
                ref
                  ..invalidate(estadoSistemaProvider)
                  ..invalidate(revisionProvider);
              },
            ),
            const SizedBox(height: 8),
            Text(
              '0,5x hace que cada transición dure la mitad. "Sin animación" es lo más rápido, pero algunas pantallas '
              'cambian de golpe. Puedes volver a 1x en cualquier momento.',
              style: t.textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
          ],
          if (!activo) ...[
            _ActivarConShizuku(estado: ref.watch(shizukuProvider).value),
            const SizedBox(height: 24),
          ],
          Text('Qué es y qué no es', style: t.textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text(
            'Android no deja que una app cambie ajustes del sistema. Con ADB (la herramienta oficial de Android '
            'para desarrolladores) puedes darle a Optimo un permiso especial, solo para cambiar la velocidad de '
            'las animaciones. No es root, no anula la garantía y no toca archivos del sistema.',
          ),
          const SizedBox(height: 20),
          Text('Cómo activarlo (una sola vez)', style: t.textTheme.titleMedium),
          const SizedBox(height: 8),
          const _Paso(1, 'En el teléfono: Ajustes > Acerca del teléfono > toca 7 veces "Número de compilación".'),
          _Paso(2, 'Entra en Opciones de desarrollador y activa "Depuración por USB".',
              accion: TextButton(
                onPressed: () => ref.read(servicioRevisionProvider).abrirAjuste(AjusteSistema.desarrollador),
                child: const Text('Abrir'),
              )),
          const _Paso(3, 'En tu computadora, descarga "Android SDK Platform-Tools" desde developer.android.com '
              'y descomprímelo.'),
          const _Paso(4, 'Conecta el teléfono por USB, acepta el aviso "¿Permitir depuración por USB?" y, en una '
              'terminal dentro de esa carpeta, ejecuta:'),
          const _Comando(comandoAdb),
          const _Paso(5, 'Vuelve a Optimo: el estado de arriba cambia a "activo". Ya puedes desconectar el cable.'),
          const SizedBox(height: 20),
          Text('Para quitar el permiso', style: t.textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text('Desinstala Optimo o ejecuta:'),
          const _Comando(comandoRevocar),
        ],
      ),
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso(this.n, this.texto, {this.accion});
  final int n;
  final String texto;
  final Widget? accion;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(radius: 12, child: Text('$n', style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 12),
          Expanded(child: Text(texto)),
          ?accion,
        ]),
      );
}

class _Comando extends StatelessWidget {
  const _Comando(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
      decoration: BoxDecoration(color: cs.surfaceContainerHigh, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        Expanded(child: SelectableText(texto, style: const TextStyle(fontFamily: 'monospace', fontSize: 13))),
        IconButton(
          tooltip: 'Copiar',
          icon: const Icon(Icons.copy, size: 18),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: texto));
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Comando copiado')));
          },
        ),
      ]),
    );
  }
}

/// Activar el modo avanzado sin computadora, si Shizuku está disponible.
class _ActivarConShizuku extends ConsumerWidget {
  const _ActivarConShizuku({required this.estado});
  final EstadoShizuku? estado;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final servicio = ref.read(servicioCacheProvider);
    final e = estado;
    final (String texto, Widget? boton) = switch (e) {
      null => ('Comprobando Shizuku…', null),
      EstadoShizuku(permitido: true) => (
          'Shizuku está listo: puedes activar el modo avanzado con un toque.',
          FilledButton.icon(
            onPressed: () async {
              final r = await servicio.ejecutar(ComandoShizuku.concederAjustes);
              ref.invalidate(estadoSistemaProvider);
              if (context.mounted && !r.ok) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Shizuku no pudo conceder el permiso. Revisa que siga activo.')),
                );
              }
            },
            icon: const Icon(Icons.bolt),
            label: const Text('Activar con Shizuku'),
          ),
        ),
      EstadoShizuku(activo: true) => (
          'Shizuku está activo, pero Optimo todavía no tiene permiso.',
          FilledButton(
            onPressed: () async {
              await servicio.pedirPermiso();
              ref.invalidate(shizukuProvider);
            },
            child: const Text('Dar permiso a Optimo'),
          ),
        ),
      EstadoShizuku(instalado: true) => (
          'Shizuku está instalado pero no activo. Inícialo (depuración inalámbrica) y vuelve aquí.',
          OutlinedButton(onPressed: () => servicio.abrirShizuku(instalado: true), child: const Text('Abrir Shizuku')),
        ),
      _ => ('Con Shizuku puedes activarlo sin computadora.', null),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Sin computadora (Shizuku)', style: t.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(texto),
          if (boton != null) ...[const SizedBox(height: 12), boton],
        ]),
      ),
    );
  }
}
