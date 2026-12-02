import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../apps/apps_page.dart';
import '../historial/historial_page.dart';
import '../limpiar/limpiar_page.dart';
import '../panel/panel_page.dart';
import '../../domain/logica/novedades.dart';
import '../novedades/novedades_page.dart';
import '../providers.dart';

class InicioPage extends ConsumerStatefulWidget {
  const InicioPage({super.key});

  @override
  ConsumerState<InicioPage> createState() => _InicioPageState();
}

class _InicioPageState extends ConsumerState<InicioPage> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revisarNovedades());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Al volver a Optimo (por ejemplo, después de iniciar Shizuku o cambiar un ajuste del sistema)
  /// se descartan los estados guardados para no mostrar información vieja.
  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) {
      ref
        ..invalidate(shizukuProvider)
        ..invalidate(estadoSistemaProvider)
        ..invalidate(accesoUsoProvider);
    }
  }

  /// Después de una actualización muestra la versión nueva y sus novedades.
  Future<void> _revisarNovedades() async {
    try {
      final (v, b) = await ref.read(versionProvider.future);
      final actual = '$v+$b';
      final ajustes = ref.read(ajustesProvider);
      final nuevas = novedadesParaMostrar(
        await ref.read(novedadesProvider.future),
        ultimaVista: ajustes.ultimaVersionVista,
        actual: actual,
      );
      await ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(ultimaVersionVista: actual));
      if (nuevas.isNotEmpty && mounted) {
        await Navigator.push(
          context,
          MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => NovedadesPage(solo: nuevas)),
        );
      }
    } catch (_) {
      // sin versión o sin novedades: no se muestra nada
    }
  }

  final _visitadas = <int>{};

  @override
  Widget build(BuildContext context) {
    final i = ref.watch(pestanaProvider);
    _visitadas.add(i);
    return Scaffold(
      // Cada pestaña se construye la primera vez que se visita y luego se conserva (sin recrearla
      // en cada cambio): cambiar de pestaña es instantáneo y no repite las consultas.
      body: IndexedStack(
        index: i,
        children: [
          for (var k = 0; k < 4; k++)
            _visitadas.contains(k)
                ? switch (k) {
                    0 => const PanelPage(),
                    1 => const LimpiarPage(),
                    2 => const AppsPage(),
                    _ => const HistorialPage(),
                  }
                : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: i,
        onDestinationSelected: ref.read(pestanaProvider.notifier).ir,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Panel'),
          NavigationDestination(
              icon: Icon(Icons.cleaning_services_outlined), selectedIcon: Icon(Icons.cleaning_services), label: 'Limpiar'),
          NavigationDestination(icon: Icon(Icons.apps_outlined), selectedIcon: Icon(Icons.apps), label: 'Apps'),
          NavigationDestination(icon: Icon(Icons.history), label: 'Historial'),
        ],
      ),
    );
  }
}
