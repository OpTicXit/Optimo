import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:optimo/app.dart';
import 'package:optimo/data/almacen_local.dart';
import 'package:optimo/domain/ajustes.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/novedades.dart';
import 'package:optimo/domain/servicios.dart';
import 'package:optimo/domain/logica/desarrollador.dart';
import 'package:optimo/presentation/bateria/bateria_page.dart';
import 'package:optimo/presentation/bateria/mantenimiento_bateria_page.dart';
import 'package:optimo/presentation/comun/tarjeta.dart';
import 'package:optimo/domain/logica/juego.dart';
import 'package:optimo/domain/logica/pantalla.dart';
import 'package:optimo/presentation/desarrollador/desarrollador_page.dart';
import 'package:optimo/presentation/guiado/asistente_page.dart';
import 'package:optimo/presentation/pantalla/pantalla_page.dart';
import 'package:optimo/presentation/pantalla/pruebas_pantalla.dart';
import 'package:optimo/presentation/apps/cache_page.dart';
import 'package:optimo/presentation/providers.dart';
import 'package:optimo/presentation/rendimiento/apps_rendimiento_page.dart';
import 'package:optimo/presentation/rendimiento/benchmark_page.dart';
import 'package:optimo/presentation/rendimiento/rendimiento_page.dart';
import 'package:optimo/presentation/rendimiento/juegos_page.dart';
import 'package:optimo/presentation/limpiar/whatsapp_page.dart';
import 'package:optimo/presentation/bateria/historial_bateria_page.dart';
import 'package:optimo/presentation/soporte/soporte_page.dart';
import 'package:optimo/presentation/sistema/sistema_page.dart';
import 'package:optimo/core/tema.dart';

import 'falsos.dart';

class Montaje {
  Montaje(this.medios, this.apps, this.permisos, this.historial, this.revision, this.cache, this.actualizaciones);
  final RevisionFalsa revision;
  final CacheFalsa cache;
  final ActualizacionesFalsas actualizaciones;
  final MediosFalso medios;
  final AppsFalso apps;
  final PermisosFalso permisos;
  final HistorialEnMemoria historial;
  late final RendimientoFalso rendimiento;
  late final DispositivoFalso dispositivo;
  final benchmark = BenchmarkFalso();
}

Future<Montaje> montar(
  WidgetTester tester, {
  MediosFalso? medios,
  AppsFalso? apps,
  PermisosFalso? permisos,
  Ajustes ajustes = const Ajustes(introVista: true),
  int sdk = 35,
  RevisionFalsa? revision,
  EstadoShizuku? shizuku,
  ActualizacionesFalsas? actualizaciones,
  List<Novedad> novedades = const [],
  String? errorPrevio,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final appsF = apps ?? AppsFalso();
  final dispF = DispositivoFalso(sdk: sdk)..error = errorPrevio;
  final m = Montaje(medios ?? MediosFalso(), appsF, permisos ?? PermisosFalso(), HistorialEnMemoria(),
      revision ?? RevisionFalsa(), CacheFalsa(appsF, estadoInicial: shizuku ?? const EstadoShizuku(instalado: false, activo: false, permitido: false)),
      actualizaciones ?? ActualizacionesFalsas());
  m.rendimiento = RendimientoFalso(permitido: shizuku?.permitido ?? false);
  m.dispositivo = dispF;
  final repoAjustes = AjustesEnMemoria(ajustes);
  m.cache
    ..dispositivo = dispF
    ..revision = m.revision;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      servicioDispositivoProvider.overrideWithValue(dispF),
      servicioMediosProvider.overrideWithValue(m.medios),
      servicioAppsProvider.overrideWithValue(m.apps),
      servicioPermisosProvider.overrideWithValue(m.permisos),
      ejecutorAnalisisProvider.overrideWithValue(EjecutorFalso(FuenteFalsa())),
      servicioRevisionProvider.overrideWithValue(m.revision),
      servicioCacheProvider.overrideWithValue(m.cache),
      servicioActualizacionesProvider.overrideWithValue(m.actualizaciones),
      servicioRendimientoProvider.overrideWithValue(m.rendimiento),
      servicioBenchmarkProvider.overrideWithValue(m.benchmark),
      novedadesProvider.overrideWith((ref) async => novedades),
      repoHistorialProvider.overrideWithValue(m.historial),
      repoAjustesProvider.overrideWithValue(repoAjustes),
    ],
    child: const OptimoApp(),
  ));
  await tester.pumpAndSettle();
  ultimoRepoAjustes = repoAjustes;
  return m;
}

late AjustesEnMemoria ultimoRepoAjustes;

/// Desplaza la lista visible hasta `f`, lo centra y lo toca.
Future<void> verYTocar(WidgetTester tester, Finder f, {bool primera = false, bool asentar = true}) async {
  final lista = find.byType(Scrollable).hitTestable();
  await tester.dragUntilVisible(f, primera ? lista.first : find.byType(Scrollable).last, const Offset(0, -250));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  if (asentar) await tester.pumpAndSettle();
}

Future<void> irA(WidgetTester tester, String pestana) async {
  await tester.tap(find.text(pestana).last);
  await tester.pumpAndSettle();
}

Future<void> abrirHerramienta(WidgetTester tester, String nombre) async {
  await irA(tester, 'Limpiar');
  await tester.dragUntilVisible(find.text(nombre), find.byType(Scrollable).last, const Offset(0, -200));
  await tester.ensureVisible(find.text(nombre));
  await tester.pumpAndSettle();
  await tester.tap(find.text(nombre));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('la introducción tiene 3 pasos y lleva al panel', (tester) async {
    await montar(tester, ajustes: const Ajustes());
    expect(find.text('Libera espacio de verdad'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Sin trucos'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Modo guiado'), findsOneWidget); // viene activado
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Qué quieres hacer hoy?'), findsOneWidget);
    expect(find.text('Revisión del teléfono'), findsOneWidget);
  });

  testWidgets('el panel muestra almacenamiento, batería, RAM informativa y equipo', (tester) async {
    await montar(tester);
    expect(find.text('32,0 GB'), findsWidgets); // libre (indicador y tarjeta)
    expect(find.text('libres de 128 GB'), findsOneWidget);
    expect(find.text('75 %'), findsOneWidget); // usado
    expect(find.text('76 %'), findsWidgets); // batería (indicador y tarjeta)
    await tester.dragUntilVisible(find.text('Cargando (USB)'), find.byType(Scrollable).first, const Offset(0, -300));
    expect(find.text('Cargando (USB)'), findsOneWidget);
    await tester.dragUntilVisible(find.textContaining('Pixel 8'), find.byType(Scrollable).first, const Offset(0, -300));
    expect(find.textContaining('no hace el teléfono más rápido'), findsOneWidget);
    expect(find.textContaining('Google Pixel 8'), findsOneWidget);
  });

  testWidgets('ningún texto promete velocidad ni usa alarmas falsas', (tester) async {
    await montar(tester);
    for (final p in ['Panel', 'Limpiar', 'Apps', 'Historial']) {
      await irA(tester, p);
      final textos = tester.widgetList<Text>(find.byType(Text)).map((t) => (t.data ?? '').toLowerCase()).join(' ');
      for (final prohibida in ['boost', 'acelerar tu', 'virus', 'enfriar', 'peligro', 'urgente']) {
        expect(textos.contains(prohibida), isFalse, reason: '"$prohibida" en $p');
      }
    }
  });

  testWidgets('sin permiso se explica el motivo antes de pedirlo', (tester) async {
    final m = await montar(tester, permisos: PermisosFalso(EstadoPermiso.denegado));
    await abrirHerramienta(tester, 'Archivos grandes');
    expect(find.text('Permiso para leer tus fotos, videos y audio'), findsOneWidget);
    expect(m.permisos.pedidos, 0);
    await tester.tap(find.text('Dar permiso'));
    await tester.pumpAndSettle();
    expect(m.permisos.pedidos, 1);
    expect(find.text('video_1'), findsOneWidget);
  });

  testWidgets('archivos grandes: seleccionar, borrar con el sistema y registrar en el historial', (tester) async {
    final m = await montar(tester);
    await abrirHerramienta(tester, 'Archivos grandes');
    expect(find.text('video_1'), findsOneWidget);
    expect(find.text('video_2'), findsOneWidget);
    await tester.tap(find.byType(Checkbox).at(1)); // el primero es "Seleccionar todo"
    await tester.pumpAndSettle();
    expect(find.text('Borrar 1 · 900 MB'), findsOneWidget);
    await tester.tap(find.text('Borrar 1 · 900 MB'));
    await tester.pumpAndSettle();
    expect(m.medios.borrados.single.id, 1);
    expect(m.historial.todos().single.bytes, 900 * mb);
    expect(find.text('video_1'), findsNothing);
    expect(find.textContaining('Liberaste 900 MB'), findsOneWidget);
  });

  testWidgets('si el usuario cancela el diálogo del sistema no se registra nada', (tester) async {
    final m = await montar(tester, medios: MediosFalso(aceptarBorrado: false));
    await abrirHerramienta(tester, 'Archivos grandes');
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Borrar 1'));
    await tester.pumpAndSettle();
    expect(m.historial.todos(), isEmpty);
    expect(find.text('video_1'), findsOneWidget);
  });

  testWidgets('en Android 10 o anterior Optimo pide confirmación propia', (tester) async {
    final m = await montar(tester, sdk: 29);
    await abrirHerramienta(tester, 'Archivos grandes');
    await tester.tap(find.byType(Checkbox).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Borrar 1'));
    await tester.pumpAndSettle();
    expect(find.text('¿Borrar 1 archivo?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();
    expect(m.medios.borrados, isEmpty);
  });

  testWidgets('duplicados: analiza con progreso y preselecciona solo la copia exacta', (tester) async {
    await montar(tester);
    await abrirHerramienta(tester, 'Fotos duplicadas y parecidas');
    await tester.tap(find.text('Analizar fotos'));
    await tester.pumpAndSettle();
    expect(find.text('Duplicadas (1)'), findsOneWidget);
    expect(find.text('Parecidas (1)'), findsOneWidget);
    expect(find.textContaining('Borrar 1 ·'), findsOneWidget); // solo la copia exacta
  });

  testWidgets('capturas agrupadas por mes', (tester) async {
    await montar(tester);
    await abrirHerramienta(tester, 'Capturas de pantalla');
    expect(find.text('Noviembre de 2026'), findsOneWidget);
    expect(find.text('Septiembre de 2026'), findsOneWidget);
    await tester.tap(find.text('Noviembre de 2026'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Borrar 4'), findsOneWidget); // las capturas se preseleccionan
  });

  testWidgets('categorías muestran la vista parcial con explicación', (tester) async {
    await montar(tester);
    await abrirHerramienta(tester, 'Almacenamiento por categorías');
    expect(find.text('Videos'), findsOneWidget);
    expect(find.text('30,0 GB'), findsOneWidget);
    await tester.dragUntilVisible(find.textContaining('Vista parcial:'), find.byType(Scrollable).last, const Offset(0, -300));
    expect(find.textContaining('Vista parcial:'), findsOneWidget);
  });

  testWidgets('apps: explica el acceso de uso y abre Ajustes; nunca desinstala', (tester) async {
    final m = await montar(tester);
    await irA(tester, 'Apps');
    expect(find.text('Activa el acceso a datos de uso'), findsOneWidget);
    await tester.tap(find.text('Abrir Ajustes'));
    await tester.pumpAndSettle();
    expect(m.apps.ajustesAbiertos, 1);
  });

  testWidgets('apps con acceso: ordenadas por tiempo y abren su página de información', (tester) async {
    final m = await montar(tester, apps: AppsFalso(acceso: true));
    await irA(tester, 'Apps');
    expect(find.text('4 h 5 min'), findsOneWidget); // total
    final yVideos = tester.getTopLeft(find.widgetWithText(ListTile, 'Videos')).dy;
    final yChat = tester.getTopLeft(find.widgetWithText(ListTile, 'Chat')).dy;
    expect(yVideos, lessThan(yChat));
    await tester.tap(find.widgetWithText(ListTile, 'Chat'));
    await tester.pumpAndSettle();
    expect(m.apps.infoAbierta, ['com.ejemplo.chat']);
  });

  testWidgets('el historial suma lo liberado', (tester) async {
    final m = await montar(tester);
    await m.historial.agregar(RegistroLimpieza(
        fecha: DateTime.now(), bytes: 2 * gb, cantidad: 3, origen: OrigenLimpieza.videosAntiguos));
    await m.historial.agregar(RegistroLimpieza(
        fecha: DateTime.now(), bytes: gb ~/ 2, cantidad: 10, origen: OrigenLimpieza.capturas));
    // recarga del notifier
    final contenedor = ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));
    contenedor.invalidate(historialProvider);
    await irA(tester, 'Historial');
    expect(find.text('2,5 GB'), findsOneWidget);
    expect(find.text('Videos antiguos'), findsOneWidget);
    expect(find.text('13 archivos en 2 limpiezas'), findsOneWidget);
  });

  testWidgets('la revisión aparece en el panel con su puntuación', (tester) async {
    await montar(tester);
    expect(find.text('Revisión del teléfono'), findsOneWidget);
    expect(find.text('85'), findsOneWidget); // 100 - 10 (animaciones) - 5 (ahorro)
  });

  testWidgets('revisión sin ADB: guía para reducir animaciones y abre Ajustes', (tester) async {
    final m = await montar(tester);
    await tester.tap(find.text('Revisión del teléfono'));
    await tester.pumpAndSettle();
    expect(find.text('Ahorro de batería activado'), findsOneWidget);
    expect(find.textContaining('Animaciones a velocidad normal'), findsOneWidget);
    await tester.tap(find.text('Hacerlo a mano'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir Opciones de desarrollador'));
    await tester.pumpAndSettle();
    expect(m.revision.abiertos, [AjusteSistema.desarrollador]);
  });

  testWidgets('revisión con ADB: aplica 0,5x y se puede volver a 1x', (tester) async {
    final m = await montar(tester, revision: RevisionFalsa(puedeEscribir: true));
    await tester.tap(find.text('Revisión del teléfono'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aplicar 0,5x'));
    await tester.pumpAndSettle();
    expect(m.revision.escala, 0.5);
    // el aviso del primer cambio tapa el botón de abajo
    ScaffoldMessenger.of(tester.element(find.byType(Scaffold).last)).removeCurrentSnackBar();
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Volver a 1x'), find.byType(Scrollable).last, const Offset(0, -300));
    expect(find.text('Animaciones rápidas (0,5x)'), findsOneWidget);
    await tester.tap(find.text('Volver a 1x'));
    await tester.pumpAndSettle();
    expect(m.revision.escala, 1);
  });

  testWidgets('modo avanzado muestra el comando de ADB', (tester) async {
    await montar(tester);
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Modo avanzado (ADB)'), find.byType(Scrollable).last, const Offset(0, -300));
    await tester.tap(find.text('Modo avanzado (ADB)'));
    await tester.pumpAndSettle();
    expect(find.text('Modo avanzado inactivo'), findsOneWidget);
    await tester.dragUntilVisible(
        find.textContaining('pm grant com.opticxit.optimo'), find.byType(Scrollable).last, const Offset(0, -300));
    expect(find.textContaining('WRITE_SECURE_SETTINGS'), findsWidgets);
  });

  testWidgets('apps sin usar: seleccionar varias y desinstalar con el diálogo del sistema', (tester) async {
    final apps = AppsFalso(acceso: true)..cancelar.add('com.ejemplo.banco');
    final m = await montar(tester, apps: apps);
    await tester.tap(find.text('Revisión del teléfono'));
    await tester.pumpAndSettle();
    await verYTocar(tester, find.textContaining('Seleccionar y desinstalar'));
    await tester.tap(find.text('Seleccionar todas (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Desinstalar 2 · 2,3 GB'), findsOneWidget);
    await tester.tap(find.text('Desinstalar 2 · 2,3 GB'));
    await tester.pumpAndSettle();
    expect(m.apps.desinstaladas, ['com.ejemplo.juego']); // el banco se canceló en el diálogo
    expect(m.historial.todos().single.origen, OrigenLimpieza.apps);
    expect(m.historial.todos().single.bytes, 2 * gb);
    expect(find.textContaining('Desinstalaste 1 app'), findsOneWidget);
  });

  testWidgets('caché: con Shizuku borra la de todas y mide lo liberado', (tester) async {
    final m = await montar(
      tester,
      apps: AppsFalso(acceso: true),
      shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: true),
    );
    await tester.tap(find.text('Revisión del teléfono'));
    await tester.pumpAndSettle();
    await verYTocar(tester, find.text('Borrar caché'));
    expect(find.text('600 MB'), findsOneWidget);
    await tester.tap(find.text('Borrar la caché de todas las apps'));
    await tester.pumpAndSettle();
    expect(m.historial.todos().single.origen, OrigenLimpieza.cache);
    expect(m.historial.todos().single.bytes, 600 * mb);
    expect(find.text('Liberaste 600 MB de caché.'), findsOneWidget);
  });

  testWidgets('caché sin Shizuku: explica cómo instalarlo y guía app por app', (tester) async {
    final m = await montar(tester, apps: AppsFalso(acceso: true));
    Navigator.of(tester.element(find.byType(Scaffold).first))
        .push(MaterialPageRoute<void>(builder: (_) => const CachePage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Instalar Shizuku'));
    expect(m.cache.abierto, isTrue);
    await tester.tap(find.widgetWithText(CheckboxListTile, 'Chat'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.textContaining('Borrar a mano'), find.byType(Scrollable).last, const Offset(0, -200));
    await tester.tap(find.textContaining('Borrar a mano'));
    await tester.pump();
    expect(m.apps.infoAbierta, ['com.ejemplo.chat']);
    expect(find.textContaining('1 de 1: Chat'), findsOneWidget);
    // el usuario va a Ajustes y vuelve
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('No cambió el tamaño de la caché.'), findsOneWidget);
  });

  testWidgets('después de actualizar muestra la versión y sus novedades', (tester) async {
    await montar(
      tester,
      ajustes: const Ajustes(introVista: true, ultimaVersionVista: '1.0.0+1'),
      novedades: const [
        Novedad(version: '1.1.0', fecha: '2026-12-02', cambios: ['Desinstalar apps en lote']),
        Novedad(version: '1.0.0', fecha: '2026-12-01', cambios: ['Primera versión']),
      ],
    );
    expect(find.text('Optimo 1.1.0'), findsOneWidget);
    expect(find.text('Desinstalar apps en lote'), findsOneWidget);
    expect(find.text('Primera versión'), findsNothing);
    await tester.tap(find.text('Entendido'));
    await tester.pumpAndSettle();
    expect(find.text('Almacenamiento'), findsOneWidget);
    expect(ultimoRepoAjustes.leer().ultimaVersionVista, '1.1.0+2');
  });

  testWidgets('en la primera instalación no muestra novedades', (tester) async {
    await montar(tester, novedades: const [
      Novedad(version: '1.1.0', fecha: '', cambios: ['x']),
    ]);
    expect(find.text('Optimo 1.1.0'), findsNothing);
    expect(ultimoRepoAjustes.leer().ultimaVersionVista, '1.1.0+2');
  });

  testWidgets('buscar actualizaciones en una versión de prueba abre la página de versiones', (tester) async {
    final m = await montar(tester);
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Buscar actualizaciones'), find.byType(Scrollable).last, const Offset(0, -300));
    expect(find.text('Versión 1.1.0 (compilación 2)'), findsOneWidget);
    await tester.tap(find.text('Buscar actualizaciones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abrir versiones'));
    await tester.pumpAndSettle();
    expect(m.actualizaciones.paginaAbierta, 1);
  });

  testWidgets('con Google Play y una versión nueva aparece el aviso en el panel', (tester) async {
    final m = await montar(tester, actualizaciones: ActualizacionesFalsas(desdePlay: true, disponible: true));
    expect(find.text('Hay una versión nueva de Optimo'), findsOneWidget);
    await tester.tap(find.text('Hay una versión nueva de Optimo'));
    await tester.pumpAndSettle();
    expect(m.actualizaciones.actualizada, 1);
  });

  testWidgets('mantenimiento completo: analiza, aplica lo recomendado y muestra el antes y el después', (tester) async {
    final m = await montar(
      tester,
      apps: AppsFalso(acceso: true),
      shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: true),
    );
    await tester.tap(find.text('Mantenimiento completo'));
    await tester.pumpAndSettle();
    m.apps.llamadasUso = 0;
    await tester.tap(find.text('Iniciar análisis completo'));
    await tester.pumpAndSettle();
    expect(find.text('Resultado del análisis'), findsOneWidget);
    expect(find.textContaining('Google Tensor G3'), findsNothing); // va en "Más detalles"
    await tester.tap(find.text('Más detalles del teléfono'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Google Tensor G3'), findsOneWidget);
    // el escaneo pesado de apps (íconos y tamaños) se hace una sola vez en todo el análisis
    expect(m.apps.llamadasUso, 1);
    // caché, animaciones y optimizar; cerrar apps no se marca
    await verYTocar(tester, find.text('Aplicar 3 ajustes'));
    expect(find.text('Mantenimiento terminado'), findsOneWidget);
    expect(m.cache.ejecutados, [ComandoShizuku.borrarCaches, ComandoShizuku.animaciones05, ComandoShizuku.optimizarApps]);
    expect(find.text('−600 MB'), findsOneWidget);
    expect(m.historial.todos().single.origen, OrigenLimpieza.cache);
  });

  testWidgets('mantenimiento sin Shizuku: los ajustes que lo necesitan quedan desactivados', (tester) async {
    await montar(tester, apps: AppsFalso(acceso: true));
    await tester.tap(find.text('Mantenimiento completo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Iniciar análisis completo'));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(find.text('Elige al menos un ajuste'), find.byType(Scrollable).last, const Offset(0, -250));
    expect(find.text('Configurar Shizuku para activar más ajustes'), findsOneWidget);
  });

  testWidgets('cerrar apps en segundo plano muestra la RAM antes y después con la advertencia', (tester) async {
    final m = await montar(tester, shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: true));
    await verYTocar(tester, find.text('Cerrar apps en segundo plano'), primera: true);
    expect(m.cache.ejecutados, [ComandoShizuku.cerrarSegundoPlano]);
    expect(find.textContaining('3,0 GB → 4,0 GB'), findsOneWidget);
    expect(find.textContaining('no hace el teléfono más rápido'), findsWidgets);
  });

  Future<void> abrirModoAvanzado(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await verYTocar(tester, find.text('Modo avanzado (ADB)'));
  }

  testWidgets('modo avanzado: dar permiso en Shizuku y activarlo sin computadora', (tester) async {
    final m = await montar(tester, shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: false));
    await abrirModoAvanzado(tester);
    await tester.tap(find.text('Dar permiso a Optimo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activar con Shizuku'));
    await tester.pumpAndSettle();
    expect(m.cache.ejecutados, [ComandoShizuku.concederAjustes]);
    expect(find.text('Modo avanzado activo'), findsOneWidget);
  });

  testWidgets('si Shizuku se inicia con Optimo abierto, al volver se actualiza el estado', (tester) async {
    final m = await montar(tester, shizuku: const EstadoShizuku(instalado: true, activo: false, permitido: false));
    await abrirModoAvanzado(tester);
    expect(find.textContaining('no activo'), findsOneWidget);
    // el usuario va a Shizuku, lo inicia y autoriza a Optimo
    m.cache.estadoInicial = const EstadoShizuku(instalado: true, activo: true, permitido: true);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Activar con Shizuku'), findsOneWidget);
  });

  testWidgets('variante GitHub: avisa de la versión nueva, descarga e instala', (tester) async {
    final m = await montar(tester, actualizaciones: ActualizacionesFalsas(github: true, disponible: true));
    await tester.tap(find.text('Hay una versión nueva de Optimo'));
    await tester.pumpAndSettle();
    expect(find.text('Optimo 1.3.0 disponible'), findsOneWidget);
    expect(find.text('Actualizador integrado'), findsOneWidget);
    await tester.tap(find.text('Descargar e instalar'));
    await tester.pumpAndSettle();
    expect(m.actualizaciones.instaladas, 1);
    expect(find.text('Instalando'), findsOneWidget);
  });

  testWidgets('variante GitHub: si la firma no coincide lo explica y ofrece la página de versiones', (tester) async {
    final m = await montar(
      tester,
      actualizaciones: ActualizacionesFalsas(github: true, disponible: true, resultado: ResultadoInstalacion.firmaDistinta),
    );
    await tester.tap(find.text('Hay una versión nueva de Optimo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descargar e instalar'));
    await tester.pumpAndSettle();
    expect(find.text('Firma distinta'), findsOneWidget);
    await tester.tap(find.text('Abrir versiones'));
    await tester.pumpAndSettle();
    expect(m.actualizaciones.paginaAbierta, 1);
  });

  testWidgets('variante GitHub al día: dice que ya es la más reciente', (tester) async {
    await montar(tester, actualizaciones: ActualizacionesFalsas(github: true));
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await verYTocar(tester, find.text('Buscar actualizaciones'));
    expect(find.text('Tienes la versión más reciente.'), findsOneWidget);
  });

  test('el enlace de soporte abre el WhatsApp correcto con el mensaje listo', () {
    final u = enlaceWhatsApp(motivo: MotivoSoporte.shizuku, version: '1.4.0 (6)', equipo: 'Motorola edge 40 neo, Android 14');
    expect(u.host, 'wa.me');
    expect(u.path, '/573024432590');
    final texto = u.queryParameters['text']!;
    expect(texto, contains('Ayuda con Shizuku'));
    expect(texto, contains('1.4.0 (6)'));
    expect(texto, contains('Motorola edge 40 neo'));
  });

  testWidgets('modo guiado: el asistente lleva paso a paso hasta la herramienta', (tester) async {
    await montar(tester, ajustes: const Ajustes(introVista: true, modoGuiado: true));
    await tester.tap(find.text('¿Qué quieres hacer hoy?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liberar espacio'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 1 de 4'), findsOneWidget);
    await tester.tap(find.text('Siguiente paso'));
    await tester.pumpAndSettle();
    expect(find.text('Paso 2 de 4'), findsOneWidget);
    await tester.tap(find.text('Buscar fotos repetidas'));
    await tester.pumpAndSettle();
    expect(find.text('Analizar fotos'), findsOneWidget);
  });

  testWidgets('sin modo guiado no aparecen el asistente ni los consejos', (tester) async {
    await montar(tester);
    expect(find.text('¿Qué quieres hacer hoy?'), findsNothing);
    await irA(tester, 'Limpiar');
    expect(find.textContaining('¿No sabes por dónde empezar?'), findsNothing);
  });

  testWidgets('con modo guiado aparecen consejos y se pueden ocultar', (tester) async {
    await montar(tester, ajustes: const Ajustes(introVista: true, modoGuiado: true));
    await irA(tester, 'Limpiar');
    expect(find.textContaining('¿No sabes por dónde empezar?'), findsOneWidget);
    await tester.tap(find.byTooltip('Ocultar consejo').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('¿No sabes por dónde empezar?'), findsNothing);
  });

  testWidgets('elegir el color neón cambia el tema de toda la app', (tester) async {
    await montar(tester);
    await tester.tap(find.byTooltip('Ajustes'));
    await tester.pumpAndSettle();
    await verYTocar(tester, find.bySemanticsLabel('Color Rosa'));
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.darkTheme!.colorScheme.primary, coloresNeon[AcentoNeon.rosa]!.oscuro);
    expect(ultimoRepoAjustes.leer().acento, Acento.rosa);
  });

  testWidgets('soporte está en el panel y en ajustes', (tester) async {
    await montar(tester);
    await tester.tap(find.byTooltip('Soporte'));
    await tester.pumpAndSettle();
    expect(find.text('Escribir por WhatsApp'), findsOneWidget);
    expect(find.text(numeroSoporteVisible), findsOneWidget);
  });

  Future<void> abrirSistema(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(Scaffold).first))
        .push(MaterialPageRoute<void>(builder: (_) => const SistemaPage()));
    await tester.pumpAndSettle();
  }

  testWidgets('ajustes del sistema sin Shizuku: explica que lo necesita', (tester) async {
    await montar(tester);
    await abrirSistema(tester);
    expect(find.text('Necesita Shizuku'), findsOneWidget);
  });

  testWidgets('perfil juegos: guarda originales, aplica y activa el modo rendimiento en los juegos elegidos', (tester) async {
    final m = await montar(tester, shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: true));
    await abrirSistema(tester);
    // elegir modo rendimiento para "Juego"
    await tester.dragUntilVisible(find.text('Carreras'), find.byType(Scrollable).last, const Offset(0, -250));
    await tester.ensureVisible(find.text('Rendimiento').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rendimiento').first);
    await tester.pumpAndSettle();
    expect(m.cache.modos['com.ejemplo.juego'], 'performance');
    await tester.dragUntilVisible(find.text('Activar juegos'), find.byType(Scrollable).last, const Offset(0, 300));
    await tester.ensureVisible(find.text('Activar juegos'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Activar juegos'));
    await tester.pumpAndSettle();
    expect(m.cache.sistema['system:peak_refresh_rate'], '120');
    expect(m.cache.sistema['system:min_refresh_rate'], '120');
    expect(m.cache.sistema['global:animator_duration_scale'], '0.5');
    expect(ultimoRepoAjustes.leer().perfilActivo, 'juegos');
    expect(ultimoRepoAjustes.leer().originalesSistema!['global:animator_duration_scale'], '1.0');
    expect(find.text('Activo'), findsOneWidget);
  });

  testWidgets('restaurar devuelve los valores originales y apaga el modo de juego', (tester) async {
    final m = await montar(tester, shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: true));
    await abrirSistema(tester);
    await verYTocar(tester, find.text('Activar ahorro de batería'));
    expect(m.cache.sistema['global:low_power'], '1');
    await verYTocar(tester, find.text('Restaurar valores originales'));
    expect(m.cache.sistema['global:low_power'], '0');
    expect(m.cache.sistema['global:animator_duration_scale'], '1.0');
    expect(m.cache.sistema.containsKey('system:min_refresh_rate'), isFalse);
    expect(ultimoRepoAjustes.leer().originalesSistema, isNull);
  });

  testWidgets('DNS privado: elegir Cloudflare lo configura', (tester) async {
    final m = await montar(tester, shizuku: const EstadoShizuku(instalado: true, activo: true, permitido: true));
    await abrirSistema(tester);
    await verYTocar(tester, find.text('Cloudflare (rápido)'));
    expect(m.cache.sistema['global:private_dns_mode'], 'hostname');
    expect(m.cache.sistema['global:private_dns_specifier'], 'one.one.one.one');
  });

  group('1.5', () {
    const conShizuku = EstadoShizuku(instalado: true, activo: true, permitido: true);

    Future<void> abrir(WidgetTester tester, Widget pagina) async {
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => pagina));
      await tester.pumpAndSettle();
    }

    testWidgets('el panel tiene accesos a batería, pantalla y juego y red', (tester) async {
      await montar(tester);
      await verYTocar(tester, find.text('Juego y red'), primera: true);
      expect(find.text('Opciones de desarrollador'), findsOneWidget);
      expect(find.text('Forzar frecuencia de actualización máxima'), findsOneWidget);
      expect(find.text('Activa Shizuku para cambiarlas con un toque'), findsOneWidget);
      expect(find.byType(Switch), findsNothing); // sin Shizuku solo la guía
    });

    testWidgets('guía: cambiar una opción guarda el original y se puede restaurar', (tester) async {
      final m = await montar(tester, shizuku: conShizuku);
      await abrir(tester, const DesarrolladorPage(categoria: CategoriaDev.red));
      expect(find.text('Datos móviles siempre activos'), findsOneWidget);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();
      expect(m.cache.sistema['global:mobile_data_always_on'], '0');
      final originales = ultimoRepoAjustes.leer().originalesSistema!;
      expect(originales['global:mobile_data_always_on'], '1');
      expect(originales.containsKey('global:wifi_scan_throttle_enabled'), isTrue);
      await verYTocar(tester, find.text('Restaurar valores originales'));
      expect(m.cache.sistema['global:mobile_data_always_on'], '1');
      expect(ultimoRepoAjustes.leer().originalesSistema, isNull);
    });

    testWidgets('guía: animaciones a 0,5x desde la categoría juegos', (tester) async {
      final m = await montar(tester, shizuku: conShizuku);
      await abrir(tester, const DesarrolladorPage());
      await tester.tap(find.text('0,5x'));
      await tester.pumpAndSettle();
      expect(m.cache.sistema['global:window_animation_scale'], '0.5');
      expect(m.cache.sistema['global:animator_duration_scale'], '0.5');
    });

    testWidgets('batería: datos en vivo, capacidad estimada y desgaste', (tester) async {
      await montar(tester);
      await verYTocar(tester, find.text('Batería').at(1), primera: true); // acceso directo (el primero es el indicador)
      expect(find.text('Cargando por USB'), findsOneWidget);
      expect(find.text('Entrando: ≈ 1450 mA'), findsOneWidget);
      expect(find.text('4575 mAh'), findsOneWidget);
      expect(find.text('≈ 4211 mAh'), findsOneWidget);
      expect(find.text('8 %'), findsOneWidget);
      await verYTocar(tester, find.text('Abrir ajustes de batería'));
    });

    testWidgets('pantalla: datos, prueba táctil y multitáctil', (tester) async {
      await montar(tester);
      await abrir(tester, const PantallaPage());
      expect(find.text('6,2"'), findsOneWidget);
      expect(find.text('HDR10, HLG'), findsOneWidget);
      await verYTocar(tester, find.text('Prueba táctil'));
      // un trazo de lado a lado marca una fila
      final g = await tester.startGesture(const Offset(5, 300));
      await g.moveTo(const Offset(410, 300));
      await g.up();
      await tester.pump();
      expect(find.textContaining('Pasa el dedo por toda la pantalla'), findsOneWidget);
      await tester.tap(find.text('Terminar'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Quedaron'), findsOneWidget);
      await tester.tap(find.text('Listo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();
      await verYTocar(tester, find.text('Multitáctil'));
      final a = await tester.startGesture(const Offset(100, 200));
      final b = await tester.startGesture(const Offset(300, 500));
      await tester.pump();
      expect(find.text('Máximo detectado: 2'), findsOneWidget);
      await a.up();
      await b.up();
      await tester.pump();
      expect(find.text('Dedos ahora: 0'), findsOneWidget);
    });

    testWidgets('pantalla: la prueba táctil completa dice que todo responde', (tester) async {
      await montar(tester);
      await abrir(tester, const PruebaTactilPage());
      final tam = tester.getSize(find.byType(Listener).first);
      for (var y = 10.0; y < tam.height; y += 20) {
        final g = await tester.startGesture(Offset(1, y));
        await g.moveTo(Offset(tam.width - 1, y));
        await g.up();
      }
      await tester.pumpAndSettle();
      expect(find.text('Toda la pantalla responde'), findsOneWidget);
    });

    testWidgets('pantalla: la frecuencia real se mide con los cuadros', (tester) async {
      await montar(tester);
      // la animación nunca se detiene: se usa pump en lugar de pumpAndSettle
      Navigator.of(tester.element(find.byType(Scaffold).first))
          .push(MaterialPageRoute<void>(builder: (_) => const PruebaFrecuenciaPage(declaradaHz: 120)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(microseconds: 8333));
      }
      expect(find.text('120 Hz'), findsOneWidget);
      expect(find.textContaining('por debajo de su máximo'), findsNothing);
    });

    testWidgets('pantalla: ajustes del toque con Shizuku', (tester) async {
      final m = await montar(tester, shizuku: conShizuku);
      await abrir(tester, const PantallaPage());
      await verYTocar(tester, find.text('Largo'));
      expect(m.cache.sistema['secure:long_press_timeout'], '1500');
      await verYTocar(tester, find.text('Abrir ajustes de pantalla'));
      expect(m.revision.abiertos, contains(AjusteSistema.pantalla));
    });

    testWidgets('el asistente tiene guías de juegos y de pantalla', (tester) async {
      await montar(tester);
      await abrir(tester, const AsistentePage());
      expect(find.text('Jugar mejor'), findsOneWidget);
      await verYTocar(tester, find.text('Revisar la pantalla'));
      expect(find.text('Prueba táctil'), findsOneWidget);
    });

    testWidgets('las pantallas nuevas caben en un teléfono pequeño (320 dp)', (tester) async {
      await montar(tester, shizuku: conShizuku);
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      for (final p in const [DesarrolladorPage(), BateriaPage(), PantallaPage(), MantenimientoBateriaPage(), MedicionBateriaPage(), ReparadorPixelesPage()]) {
        await abrir(tester, p);
        expect(tester.takeException(), isNull, reason: '$p');
        for (var i = 0; i < 6; i++) {
          await tester.drag(find.byType(Scrollable).last, const Offset(0, -500));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$p');
        }
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();
      }
    });
  });

  group('1.6', () {
    Future<void> abrir(WidgetTester tester, Widget pagina) async {
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => pagina));
      await tester.pumpAndSettle();
    }

    testWidgets('un dato largo va debajo de la etiqueta y uno corto en la misma línea', (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 300,
            child: Column(children: [
              Dato('Kernel', '5.10.240-android12-9-00038-gd39eb19e2e28-ab15938401'),
              Dato('RAM', '2 GB'),
            ]),
          ),
        ),
      ));
      final etiqueta = tester.getTopLeft(find.text('Kernel'));
      final valor = tester.getTopLeft(find.textContaining('5.10.240'));
      expect(valor.dy, greaterThan(etiqueta.dy)); // debajo
      expect(valor.dx, etiqueta.dx); // alineado a la izquierda
      expect(tester.getTopLeft(find.text('2 GB')).dy, closeTo(tester.getTopLeft(find.text('RAM')).dy, 1));
      expect(tester.getTopRight(find.text('2 GB')).dx, closeTo(300, 1)); // pegado a la derecha
    });

    testWidgets('batería: medir la carga da la velocidad y mantiene la pantalla encendida', (tester) async {
      final m = await montar(tester);
      await abrir(tester, const BateriaPage(intervalo: Duration(hours: 1)));
      await verYTocar(tester, find.text('Medir carga y consumo'));
      Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
      await tester.pumpAndSettle();
      await abrir(tester, const MedicionBateriaPage(duracion: Duration(seconds: 6), intervalo: Duration(seconds: 1)));
      await tester.tap(find.text('Empezar'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Midiendo la carga…'), findsOneWidget);
      expect(m.revision.pantallaEncendida, isTrue);
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Carga normal'), findsOneWidget);
      expect(find.text('≈ 1450 mA'), findsOneWidget);
      expect(find.text('≈ 42 min'), findsOneWidget);
      expect(m.revision.pantallaEncendida, isFalse);
    });

    testWidgets('batería a fondo: cada paso abre su ajuste y se marca hecho', (tester) async {
      final m = await montar(tester);
      await abrir(tester, const MantenimientoBateriaPage());
      expect(find.text('0 de 6 pasos'), findsOneWidget);
      await verYTocar(tester, find.text('Abrir uso de batería'));
      expect(m.revision.abiertos, contains(AjusteSistema.usoBateria));
      await tester.dragUntilVisible(find.text('1 de 6 pasos'), find.byType(Scrollable).last, const Offset(0, 300));
      expect(find.text('1 de 6 pasos'), findsOneWidget);
      await tester.dragUntilVisible(find.text('Recalibrar el indicador del %'), find.byType(Scrollable).last, const Offset(0, -300));
      expect(find.textContaining('no repara la batería'), findsOneWidget);
    });

    testWidgets('pantalla: tocar los 9 objetivos exactos da un toque preciso', (tester) async {
      await montar(tester);
      await abrir(tester, const PantallaPage());
      await verYTocar(tester, find.text('Precisión del toque'));
      final area = tester.getSize(find.byType(Scaffold).last);
      for (final (x, y) in objetivosPrecision) {
        await tester.tapAt(Offset(x * area.width, y * area.height));
        await tester.pump();
      }
      await tester.pumpAndSettle();
      expect(find.text('El toque es preciso'), findsOneWidget);
      expect(find.textContaining('Error promedio: 0,0 mm'), findsOneWidget);
    });

    testWidgets('pantalla: el reparador de píxeles avisa de los destellos y se detiene con doble toque', (tester) async {
      final m = await montar(tester);
      await abrir(tester, const PantallaPage());
      await verYTocar(tester, find.text('Píxeles atascados'));
      expect(find.textContaining('epilepsia fotosensible'), findsOneWidget);
      await verYTocar(tester, find.text('Empezar'), asentar: false);
      await tester.pump(const Duration(seconds: 1));
      expect(m.revision.pantallaEncendida, isTrue);
      expect(find.textContaining('doble toque para salir'), findsOneWidget);
      await tester.tapAt(const Offset(20, 300));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(const Offset(20, 300));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(m.revision.pantallaEncendida, isFalse);
      expect(find.text('Empezar'), findsOneWidget);
    });

    testWidgets('pantalla: calibración honesta y arreglos plegados', (tester) async {
      await montar(tester);
      await abrir(tester, const PantallaPage());
      await tester.dragUntilVisible(find.text('Calibración'), find.byType(Scrollable).last, const Offset(0, -250));
      expect(find.text('Calibración'), findsOneWidget);
      expect(find.textContaining('ninguna app puede recalibrarlo'), findsOneWidget);
      await verYTocar(tester, find.text('Evitar pantalla quemada (OLED)'));
      expect(find.text('Usa el tema oscuro'), findsOneWidget);
    });

    testWidgets('el panel muestra 3 indicadores y 8 accesos sin cortar textos', (tester) async {
      await montar(tester);
      expect(find.text('Liberado'), findsNothing);
      for (final a in ['Limpiar', 'Duplicadas', 'Batería', 'Pantalla', 'Juego y red', 'Perfiles', 'Rendimiento', 'Soporte']) {
        expect(find.text(a), findsWidgets, reason: a);
      }
    });
  });

  group('1.7', () {
    const conShizuku = EstadoShizuku(instalado: true, activo: true, permitido: true);

    Future<void> abrir(WidgetTester tester, Widget pagina) async {
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => pagina));
      await tester.pumpAndSettle();
    }

    testWidgets('rendimiento: monitor con estado térmico, núcleos y aviso de reinicio', (tester) async {
      await montar(tester);
      await verYTocar(tester, find.text('Rendimiento'), primera: true);
      expect(find.text('Tibio'), findsOneWidget);
      expect(find.text('62 %'), findsOneWidget);
      expect(find.text('Núcleos: 3 de 4 activos'), findsOneWidget);
      expect(find.text('9 días'), findsOneWidget);
      expect(find.textContaining('Reinícialo'), findsOneWidget);
      await tester.dragUntilVisible(find.text('Compilar juegos al máximo'), find.byType(Scrollable).last, const Offset(0, -250));
      expect(find.text('Quitar apps preinstaladas'), findsOneWidget);
      expect(find.textContaining('necesita Shizuku'), findsNWidgets(4));
    });

    testWidgets('benchmark: mide, guarda en el historial y compara con la anterior', (tester) async {
      final m = await montar(tester);
      await abrir(tester, const BenchmarkPage(duracion: Duration(milliseconds: 100)));
      await tester.tap(find.text('Medir'));
      await tester.pumpAndSettle();
      expect(find.text('Resultado'), findsOneWidget);
      expect(find.text('50 pts'), findsOneWidget);
      expect(find.text('12,5 GB/s'), findsOneWidget);
      expect(find.text('850 MB/s'), findsOneWidget);
      expect(ultimoRepoAjustes.leer().benchmarks, hasLength(1));
      expect(m.revision.pantallaEncendida, isFalse);
      await verYTocar(tester, find.text('Medir otra vez'));
      expect(ultimoRepoAjustes.leer().benchmarks, hasLength(2));
      expect(find.text('50 pts  (igual)'), findsOneWidget);
      expect(find.text('Historial'), findsOneWidget);
    });

    testWidgets('calentamiento: grafica las rondas y da el rendimiento sostenido', (tester) async {
      await montar(tester);
      await abrir(tester, const CalentamientoPage(ronda: Duration(seconds: 60)));
      await tester.tap(find.text('3 min'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Empezar'));
      await tester.pumpAndSettle();
      // rondas falsas: 4000, 4000, 3800 y 3500 → (4000+3800+3500)/3/4000 = 94 %
      expect(find.text('Rendimiento por ronda'), findsOneWidget);
      await tester.dragUntilVisible(find.text('Mantiene bien el rendimiento'), find.byType(Scrollable).last, const Offset(0, -200));
      expect(find.text('94 %'), findsOneWidget);
    });

    testWidgets('debloat: solo apps de la lista; desactivar, quitar y restaurar', (tester) async {
      final m = await montar(tester, shizuku: conShizuku);
      await abrir(tester, const DebloatPage());
      expect(find.text('Facebook App Manager'), findsOneWidget);
      expect(find.text('Bixby Voice'), findsOneWidget);
      expect(find.textContaining('systemui'), findsNothing);
      expect(find.text('3 encontradas · 0 desactivadas o quitadas'), findsOneWidget);
      // Bixby: desactivar con el interruptor
      final filaBixby = find.ancestor(of: find.text('Bixby Voice'), matching: find.byType(Card));
      await tester.tap(find.descendant(of: filaBixby, matching: find.byType(Switch)));
      await tester.pumpAndSettle();
      expect(m.rendimiento.acciones, ['desactivar:com.samsung.android.bixby.agent']);
      // Facebook App Manager (del sistema): quitar y restaurar
      final filaFb = find.ancestor(of: find.text('Facebook App Manager'), matching: find.byType(Card));
      await tester.tap(find.descendant(of: filaFb, matching: find.byType(PopupMenuButton<int>)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Quitar (libera espacio)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Quitar'));
      await tester.pumpAndSettle();
      expect(find.text('Quitada'), findsOneWidget);
      await tester.tap(find.text('Restaurar'));
      await tester.pumpAndSettle();
      expect(m.rendimiento.acciones.last, 'restaurar:com.facebook.appmanager');
      // Facebook (instalada como app normal) no ofrece "Quitar": no se podría restaurar
      final filaKatana = find.ancestor(of: find.text('Facebook'), matching: find.byType(Card));
      expect(find.descendant(of: filaKatana, matching: find.byType(PopupMenuButton<int>)), findsNothing);
    });

    testWidgets('debloat sin Shizuku explica cómo configurarlo', (tester) async {
      await montar(tester);
      await abrir(tester, const DebloatPage());
      expect(find.text('Necesita Shizuku'), findsOneWidget);
    });

    testWidgets('segundo plano: ordena de menos a más usada y restringe', (tester) async {
      final m = await montar(tester, shizuku: conShizuku, apps: AppsFalso(acceso: true));
      await abrir(tester, const SegundoPlanoPage());
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Banco'), findsNothing); // no está en la lista de apps del usuario del falso
      expect(tester.getTopLeft(find.text('Juego')).dy, lessThan(tester.getTopLeft(find.text('Chat')).dy));
      await tester.tap(find.widgetWithText(SwitchListTile, 'Juego'));
      await tester.pumpAndSettle();
      expect(m.rendimiento.restringidas, {'com.ejemplo.juego'});
      expect(find.text('1 restringidas'), findsOneWidget);
    });

    testWidgets('compilar juegos: compila y vuelve a lo normal', (tester) async {
      final m = await montar(tester, shizuku: conShizuku);
      await abrir(tester, const CompilarJuegosPage());
      await tester.tap(find.text('Compilar').first);
      await tester.pumpAndSettle();
      expect(m.rendimiento.acciones, ['compilarMaximo:com.ejemplo.juego']);
      expect(find.text('Compilado al máximo'), findsOneWidget);
      expect(ultimoRepoAjustes.leer().compilados, {'com.ejemplo.juego'});
      await tester.tap(find.text('Volver a normal'));
      await tester.pumpAndSettle();
      expect(m.rendimiento.acciones.last, 'compilarNormal:com.ejemplo.juego');
      expect(ultimoRepoAjustes.leer().compilados, isEmpty);
    });

    testWidgets('las pantallas de rendimiento caben en 320 dp', (tester) async {
      await montar(tester, shizuku: conShizuku, apps: AppsFalso(acceso: true));
      tester.view.physicalSize = const Size(640, 1136);
      tester.view.devicePixelRatio = 2;
      for (final p in const [RendimientoPage(), BenchmarkPage(), CalentamientoPage(), DebloatPage(), SegundoPlanoPage(), CompilarJuegosPage()]) {
        await abrir(tester, p);
        expect(tester.takeException(), isNull, reason: '$p');
        for (var i = 0; i < 4; i++) {
          await tester.drag(find.byType(Scrollable).last, const Offset(0, -500));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$p');
        }
        Navigator.of(tester.element(find.byType(Scaffold).last)).pop();
        await tester.pumpAndSettle();
      }
    });
  });

  group('1.8', () {
    const conShizuku = EstadoShizuku(instalado: true, activo: true, permitido: true);

    Future<void> abrir(WidgetTester tester, Widget pagina) async {
      Navigator.of(tester.element(find.byType(Scaffold).first)).push(MaterialPageRoute<void>(builder: (_) => pagina));
      await tester.pumpAndSettle();
    }

    testWidgets('lanzador: prepara el teléfono, abre el juego y al terminar deja todo como estaba', (tester) async {
      final m = await montar(tester, shizuku: conShizuku, ajustes: const Ajustes(introVista: true, resolucionJuego: 0.75));
      m.cache.sistema['global:low_power'] = '1';
      await abrir(tester, const LanzadorJuegosPage());
      expect(find.text('1080 × 2400 → 810 × 1800 · la GPU dibuja 44 % menos píxeles'), findsOneWidget);
      await verYTocar(tester, find.text('Jugar').first);
      expect(m.rendimiento.acciones, containsAll(['dnd:priority', 'wm:810x1800:315']));
      expect(m.rendimiento.abiertas, ['com.ejemplo.juego']);
      expect(m.cache.modos['com.ejemplo.juego'], 'performance');
      expect(m.cache.sistema['global:low_power'], '0');
      expect(m.cache.sistema['system:min_refresh_rate'], '120');
      expect(ultimoRepoAjustes.leer().sesionJuego?.paquete, 'com.ejemplo.juego');

      await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
      await tester.pumpAndSettle();
      expect(find.text('Jugando: Juego'), findsOneWidget);
      await tester.tap(find.text('Terminé de jugar'));
      await tester.pumpAndSettle();
      expect(m.rendimiento.acciones, containsAll(['dnd:off', 'wm:reset:reset']));
      expect(m.cache.modos['com.ejemplo.juego'], 'standard');
      expect(m.cache.sistema['global:low_power'], '1');
      expect(m.cache.sistema.containsKey('system:min_refresh_rate'), isFalse);
      expect(ultimoRepoAjustes.leer().sesionJuego, isNull);
      expect(find.text('Jugando: Juego'), findsNothing);
    });

    testWidgets('lanzador: la prueba de resolución vuelve sola a la normal', (tester) async {
      final m = await montar(tester, shizuku: conShizuku, ajustes: const Ajustes(introVista: true, resolucionJuego: 0.67));
      await abrir(tester, const LanzadorJuegosPage(prueba: Duration(seconds: 3)));
      await tester.tap(find.text('Probar 3 segundos'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Así se ve a'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.textContaining('Así se ve a'), findsNothing);
      expect(m.rendimiento.acciones.last, 'wm:reset:reset');
    });

    testWidgets('lanzador: sin Shizuku pide configurarlo', (tester) async {
      await montar(tester);
      await abrir(tester, const LanzadorJuegosPage());
      expect(find.text('Necesita Shizuku'), findsOneWidget);
      expect(find.text('Jugar'), findsNothing);
    });

    testWidgets('whatsapp: por tipo, enviados por ti y borrar', (tester) async {
      final m = await montar(tester);
      await abrir(tester, const WhatsappPage());
      expect(find.text('Videos'), findsOneWidget);
      expect(find.text('Notas de voz'), findsOneWidget);
      expect(find.textContaining('enviados por ti'), findsOneWidget);
      await tester.tap(find.text('Videos'));
      await tester.pumpAndSettle();
      expect(find.textContaining('9 archivos'), findsOneWidget);
      await tester.tap(find.text('Enviados por ti'));
      await tester.pumpAndSettle();
      expect(find.textContaining('3 archivos'), findsOneWidget);
      await tester.tap(find.textContaining('Borrar 3'));
      await tester.pumpAndSettle();
      if (find.text('Borrar').evaluate().isNotEmpty) {
        await tester.tap(find.text('Borrar').last);
        await tester.pumpAndSettle();
      }
      expect(m.medios.borrados, hasLength(3));
      expect(m.historial.todos().first.origen, OrigenLimpieza.whatsapp);
      expect(find.text('No hay nada aquí. 👍'), findsOneWidget);
    });

    testWidgets('historial de batería: activar, ver el resumen y apagar borra los datos', (tester) async {
      final m = await montar(tester);
      m.dispositivo.historial = historialEjemplo(DateTime(2026, 12, 7, 18));
      await abrir(tester, const HistorialBateriaPage());
      expect(find.textContaining('Actívalo'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(m.dispositivo.historialActivo, isTrue);
      expect(find.text('4,0 % por hora'), findsOneWidget);
      expect(find.text('unas 25 horas'), findsOneWidget);
      await tester.tap(find.text('7 días'));
      await tester.pumpAndSettle();
      expect(find.text('Hace 7 días'), findsOneWidget);
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Apagar'));
      await tester.pumpAndSettle();
      expect(m.dispositivo.historialActivo, isFalse);
      expect(ultimoRepoAjustes.leer().historialBateria, isFalse);
    });
  });

  group('1.8.1', () {
    const conShizuku = EstadoShizuku(instalado: true, activo: true, permitido: true);

    testWidgets('si Optimo se cerró por un error, el panel lo dice y deja copiar el detalle', (tester) async {
      await montar(tester, errorPrevio: 'java.lang.IllegalStateException: prueba');
      expect(find.text('Optimo se cerró por un error'), findsOneWidget);
      await tester.tap(find.text('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('Optimo se cerró por un error'), findsNothing);
    });

    testWidgets('sin errores no aparece el aviso', (tester) async {
      await montar(tester);
      expect(find.text('Optimo se cerró por un error'), findsNothing);
    });

    testWidgets('lanzador: si la resolución quedó cambiada, ofrece volver a la original', (tester) async {
      final m = await montar(tester, shizuku: conShizuku);
      m.rendimiento.resolucion = const ResolucionPantalla(ancho: 1080, alto: 2400, densidad: 420, anchoActual: 810, altoActual: 1800, densidadActual: 315);
      Navigator.of(tester.element(find.byType(Scaffold).first))
          .push(MaterialPageRoute<void>(builder: (_) => const LanzadorJuegosPage()));
      await tester.pumpAndSettle();
      expect(find.text('Ahora: 810 × 1800. La original es 1080 × 2400.'), findsOneWidget);
      await tester.tap(find.text('Volver a la original'));
      await tester.pumpAndSettle();
      expect(m.rendimiento.acciones.last, 'wm:reset:reset');
      expect(find.text('La resolución está cambiada'), findsNothing);
    });
  });
}
