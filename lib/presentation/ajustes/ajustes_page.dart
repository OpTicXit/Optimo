import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../domain/ajustes.dart';
import '../novedades/novedades_page.dart';
import '../providers.dart';
import '../revision/modo_avanzado_page.dart';

const urlPrivacidad = 'https://opticxit.github.io/Optimo/privacy.html';

class AjustesPage extends ConsumerWidget {
  const AjustesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(ajustesProvider);
    final n = ref.read(ajustesProvider.notifier);
    final t = Theme.of(context);
    Widget titulo(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 6),
          child: Text(s, style: t.textTheme.titleSmall?.copyWith(color: t.colorScheme.primary)),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          titulo('Limpieza'),
          ListTile(
            leading: const Icon(Icons.file_present_outlined),
            title: const Text('Archivos grandes desde'),
            trailing: DropdownButton<int>(
              value: a.umbralGrandesMb,
              underline: const SizedBox.shrink(),
              items: [
                for (final o in Ajustes.opcionesMb)
                  DropdownMenuItem(value: o, child: Text(o >= 1000 ? '1 GB' : '$o MB')),
              ],
              onChanged: (v) => n.cambiar((x) => x.copyWith(umbralGrandesMb: v)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.video_library_outlined),
            title: const Text('Videos antiguos: más de'),
            trailing: DropdownButton<int>(
              value: a.mesesVideos,
              underline: const SizedBox.shrink(),
              items: [for (final o in Ajustes.opcionesMeses) DropdownMenuItem(value: o, child: Text('$o meses'))],
              onChanged: (v) => n.cambiar((x) => x.copyWith(mesesVideos: v)),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.collections_outlined),
            title: const Text('Sensibilidad de fotos parecidas'),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 8),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 4, label: Text('Estricta')),
                  ButtonSegment(value: 6, label: Text('Normal')),
                  ButtonSegment(value: 10, label: Text('Amplia')),
                ],
                selected: {a.sensibilidad},
                onSelectionChanged: (s) => n.cambiar((x) => x.copyWith(sensibilidad: s.first)),
              ),
            ),
          ),
          titulo('Apariencia'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<ModoTema>(
              segments: const [
                ButtonSegment(value: ModoTema.sistema, label: Text('Sistema'), icon: Icon(Icons.brightness_auto)),
                ButtonSegment(value: ModoTema.claro, label: Text('Claro'), icon: Icon(Icons.light_mode)),
                ButtonSegment(value: ModoTema.oscuro, label: Text('Oscuro'), icon: Icon(Icons.dark_mode)),
              ],
              selected: {a.tema},
              onSelectionChanged: (s) => n.cambiar((x) => x.copyWith(tema: s.first)),
            ),
          ),
          titulo('Permisos que usa Optimo y por qué'),
          const ListTile(
            leading: Icon(Icons.photo_library_outlined),
            title: Text('Fotos, videos y audio'),
            subtitle: Text('Para encontrar archivos grandes, duplicados, capturas y videos antiguos. Solo lectura; '
                'para borrar, Android te pide confirmar.'),
          ),
          const ListTile(
            leading: Icon(Icons.query_stats),
            title: Text('Acceso a datos de uso (opcional)'),
            subtitle: Text('Para mostrar el tiempo de pantalla y el tamaño de cada app. Se activa en Ajustes del sistema.'),
          ),
          const ListTile(
            leading: Icon(Icons.wifi_off),
            title: Text('Sin internet'),
            subtitle: Text('Optimo no pide acceso a internet: nada sale de tu teléfono. Sin anuncios ni analítica.'),
          ),
          ListTile(
            leading: const Icon(Icons.app_settings_alt_outlined),
            title: const Text('Revisar permisos en Ajustes del sistema'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => ref.read(servicioPermisosProvider).abrirAjustesApp(),
          ),
          ListTile(
            leading: const Icon(Icons.terminal),
            title: const Text('Modo avanzado (ADB)'),
            subtitle: const Text('Opcional: permite que Optimo cambie la velocidad de las animaciones.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ModoAvanzadoPage())),
          ),
          titulo('Información'),
          ListTile(
            leading: const Icon(Icons.system_update_outlined),
            title: const Text('Buscar actualizaciones'),
            subtitle: Text(switch (ref.watch(versionProvider).value) {
              (final v, final b) => 'Versión $v (compilación $b)',
              _ => '',
            }),
            onTap: () => buscarActualizaciones(context, ref),
          ),
          ListTile(
            leading: const Icon(Icons.new_releases_outlined),
            title: const Text('Novedades'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const NovedadesPage())),
          ),
          ListTile(
            leading: const Icon(Icons.policy_outlined),
            title: const Text('Política de privacidad'),
            trailing: const Icon(Icons.open_in_new),
            onTap: () => launchUrl(Uri.parse(urlPrivacidad), mode: LaunchMode.externalApplication),
          ),
          FutureBuilder<PackageInfo>(
            future: PackageInfo.fromPlatform(),
            builder: (_, s) => ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('Optimo'),
              subtitle: Text('Versión ${s.data?.version ?? ''} · Un optimizador honesto: sin "boost" de RAM, '
                  'sin alertas falsas y sin promesas de velocidad.'),
            ),
          ),
        ],
      ),
    );
  }
}
