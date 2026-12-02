import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:optimo/app.dart';
import 'package:optimo/data/almacen_local.dart';
import 'package:optimo/domain/ajustes.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/novedades.dart';
import 'package:optimo/domain/servicios.dart';
import 'package:optimo/presentation/apps/cache_page.dart';
import 'package:optimo/presentation/providers.dart';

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
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.6;
  addTearDown(tester.view.reset);
  final appsF = apps ?? AppsFalso();
  final dispF = DispositivoFalso(sdk: sdk);
  final m = Montaje(medios ?? MediosFalso(), appsF, permisos ?? PermisosFalso(), HistorialEnMemoria(),
      revision ?? RevisionFalsa(), CacheFalsa(appsF, estadoInicial: shizuku ?? const EstadoShizuku(instalado: false, activo: false, permitido: false)),
      actualizaciones ?? ActualizacionesFalsas());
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
Future<void> verYTocar(WidgetTester tester, Finder f) async {
  await tester.dragUntilVisible(f, find.byType(Scrollable).last, const Offset(0, -250));
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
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
    await tester.tap(find.text('Empezar'));
    await tester.pumpAndSettle();
    expect(find.text('Almacenamiento'), findsOneWidget);
  });

  testWidgets('el panel muestra almacenamiento, batería, RAM informativa y equipo', (tester) async {
    await montar(tester);
    expect(find.text('32,0 GB'), findsOneWidget); // libre
    expect(find.text('libres de 128 GB'), findsOneWidget);
    expect(find.text('75 %'), findsOneWidget); // usado
    expect(find.text('76 %'), findsOneWidget); // batería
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
    await verYTocar(tester, find.text('Cerrar apps en segundo plano'));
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
}
