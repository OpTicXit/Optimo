import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'data/actualizador_github.dart';
import 'data/almacen_local.dart';
import 'data/analisis_isolate.dart';
import 'data/cache_y_actualizaciones.dart';
import 'data/canales.dart';
import 'data/permisos.dart';
import 'data/rendimiento_canal.dart';
import 'domain/logica/novedades.dart';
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
      servicioCacheProvider.overrideWithValue(ServicioCacheShizuku()),
      servicioRendimientoProvider.overrideWithValue(ServicioRendimientoCanal()),
      servicioBenchmarkProvider.overrideWithValue(ServicioBenchmarkDart()),
      servicioActualizacionesProvider.overrideWithValue(
        esVarianteGithub ? ServicioActualizacionesGithub() : ServicioActualizacionesReal(),
      ),
      novedadesProvider.overrideWith((ref) async => [
            for (final j in jsonDecode(await rootBundle.loadString('assets/novedades.json')) as List<Object?>)
              Novedad.fromJson(j! as Map<String, Object?>),
          ]),
      repoHistorialProvider.overrideWithValue(almacen.historial),
      repoAjustesProvider.overrideWithValue(almacen.ajustes),
    ],
    child: const OptimoApp(),
  ));
}
