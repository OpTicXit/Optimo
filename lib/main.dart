import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/almacen_local.dart';
import 'data/analisis_isolate.dart';
import 'data/canales.dart';
import 'data/permisos.dart';
import 'presentation/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final almacen = await AlmacenLocal.abrir();
  final dispositivo = ServicioDispositivoCanal();
  runApp(ProviderScope(
    overrides: [
      servicioDispositivoProvider.overrideWithValue(dispositivo),
      servicioMediosProvider.overrideWithValue(ServicioMediosCanal()),
      servicioAppsProvider.overrideWithValue(ServicioAppsCanal()),
      servicioPermisosProvider.overrideWithValue(ServicioPermisosReal(() async => (await dispositivo.info()).sdk)),
      ejecutorAnalisisProvider.overrideWithValue(EjecutorAnalisisIsolate()),
      servicioRevisionProvider.overrideWithValue(ServicioRevisionCanal()),
      repoHistorialProvider.overrideWithValue(almacen.historial),
      repoAjustesProvider.overrideWithValue(almacen.ajustes),
    ],
    child: const OptimoApp(),
  ));
}
