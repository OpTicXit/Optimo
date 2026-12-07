// Punto de entrada SOLO para generar capturas de pantalla (no se incluye en el AAB):
//   flutter build web --no-web-resources-cdn -t tools/main_capturas.dart -o build/capturas
// Parámetros: ?texto=1.3 (tamaño de letra)&tab=0..3&tema=claro|oscuro&ruta=grandes|duplicados|categorias|capturas&intro=1
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:optimo/app.dart';
import 'package:optimo/data/almacen_local.dart';
import 'package:optimo/domain/logica/bateria_salud.dart';
import 'package:optimo/domain/logica/juego.dart';
import 'package:optimo/domain/logica/pantalla.dart';
import 'package:optimo/domain/logica/rendimiento.dart';
import 'package:optimo/domain/ajustes.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/duplicados.dart';
import 'package:optimo/domain/servicios.dart';
import 'package:optimo/presentation/bateria/bateria_page.dart';
import 'package:optimo/presentation/bateria/mantenimiento_bateria_page.dart';
import 'package:optimo/presentation/pantalla/pruebas_pantalla.dart';
import 'package:optimo/presentation/desarrollador/desarrollador_page.dart';
import 'package:optimo/presentation/pantalla/pantalla_page.dart';
import 'package:optimo/presentation/limpiar/categorias_page.dart';
import 'package:optimo/presentation/limpiar/duplicados_page.dart';
import 'package:optimo/presentation/limpiar/grandes_page.dart';
import 'package:optimo/presentation/limpiar/meses_page.dart';
import 'package:optimo/presentation/providers.dart';
import 'package:optimo/presentation/rendimiento/apps_rendimiento_page.dart';
import 'package:optimo/presentation/rendimiento/benchmark_page.dart';
import 'package:optimo/presentation/rendimiento/rendimiento_page.dart';
import 'package:optimo/presentation/rendimiento/juegos_page.dart';
import 'package:optimo/presentation/limpiar/whatsapp_page.dart';
import 'package:optimo/presentation/bateria/historial_bateria_page.dart';
import 'package:optimo/presentation/mantenimiento/mantenimiento_notifier.dart';
import 'package:optimo/presentation/mantenimiento/mantenimiento_page.dart';
import 'package:optimo/presentation/revision/revision_page.dart';
import 'package:optimo/presentation/soporte/soporte_page.dart';
import 'package:optimo/presentation/sistema/sistema_page.dart';
import 'package:optimo/presentation/guiado/asistente_page.dart';

const _gb = 1024 * 1024 * 1024, _mb = 1024 * 1024;

/// BMP de 24 bits con un degradado (para simular miniaturas).
Uint8List _bmp(int semilla) {
  const w = 32, h = 32;
  final r = Random(semilla);
  final c1 = [r.nextInt(200), 80 + r.nextInt(150), 80 + r.nextInt(170)];
  final c2 = [r.nextInt(255), r.nextInt(255), r.nextInt(120)];
  final fila = w * 3 + (4 - (w * 3) % 4) % 4;
  final datos = ByteData(54 + fila * h);
  datos
    ..setUint8(0, 0x42)
    ..setUint8(1, 0x4D)
    ..setUint32(2, 54 + fila * h, Endian.little)
    ..setUint32(10, 54, Endian.little)
    ..setUint32(14, 40, Endian.little)
    ..setInt32(18, w, Endian.little)
    ..setInt32(22, h, Endian.little)
    ..setUint16(26, 1, Endian.little)
    ..setUint16(28, 24, Endian.little);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final t = (x + y) / (w + h);
      final o = 54 + y * fila + x * 3;
      for (var k = 0; k < 3; k++) {
        datos.setUint8(o + 2 - k, (c1[k] * (1 - t) + c2[k] * t).round());
      }
    }
  }
  return datos.buffer.asUint8List();
}

ArchivoMedio _a(int id, String nombre, int tamano, TipoMedio tipo, DateTime fecha) => ArchivoMedio(
      id: id,
      uri: 'demo://$id',
      nombre: nombre,
      tamano: tamano,
      fecha: fecha,
      tipo: tipo,
      ancho: 4000,
      alto: 3000,
    );

final _fotos = [for (var i = 0; i < 12; i++) _a(500 + i, 'IMG_2026110${i % 9}.jpg', (3 + i % 4) * _mb, TipoMedio.imagen, DateTime(2026, 11, 1 + i))];

class _Dispositivo implements ServicioDispositivo {
  @override
  Future<Almacenamiento> almacenamiento() async => const Almacenamiento(total: 128 * _gb, libre: 23 * _gb + 400 * _mb);
  @override
  Future<Memoria> memoria() async => const Memoria(total: 8 * _gb, disponible: 3 * _gb, baja: false);
  @override
  Future<Bateria> bateria() async => const Bateria(
      nivel: 76, temperaturaC: 31.5, salud: SaludBateria.buena, estado: EstadoCarga.cargando,
      conectado: 'usb', voltajeMv: 4123, tecnologia: 'Li-ion', ciclos: 212);
  @override
  Future<Hardware> hardware() async => const Hardware(
        nucleos: 8,
        frecuenciasMhz: [2050, 2050, 2050, 2050, 2350, 2350, 2350, 3000],
        chip: 'Google Tensor G3',
        kernel: '6.1.75',
        sensores: ['Acelerómetro', 'Giroscopio', 'Proximidad', 'Luz ambiental', 'Huella'],
        refrescoHz: 120,
        abis: ['arm64-v8a'],
        refrescoMaxHz: 120,
      );
  @override
  Future<DetalleBateria> bateriaDetalle() async => DetalleBateria(
        bateria: await bateria(),
        capacidadDisenoMah: 4575,
        cargaActualMah: 3200,
        corrienteMa: 1450,
      );
  @override
  Future<InfoPantalla> pantalla() async => const InfoPantalla(
        anchoPx: 1080,
        altoPx: 2400,
        xdpi: 428.6,
        ydpi: 427.2,
        densidadDpi: 420,
        refrescoHz: 120,
        frecuencias: [60, 120],
        hdr: ['HDR10', 'HLG'],
        colorAmplio: true,
        brillo: 128,
        brilloAuto: true,
      );
  @override
  Future<InfoDispositivo> info() async => const InfoDispositivo(
      fabricante: 'Google', modelo: 'Pixel 8', android: '16', sdk: 36, abi: 'arm64-v8a', pantalla: '1080 × 2400');

  @override
  Future<String> historialBateria() async => historialEjemplo(DateTime(2026, 12, 7, 18));
  @override
  Future<void> activarHistorialBateria(bool si) async {}

  @override
  Future<String?> ultimoError() async => null;
}

class _Medios implements ServicioMedios {
  @override
  Future<List<ResumenCategoria>> categorias() async => const [
        ResumenCategoria(categoria: Categoria.fotos, bytes: 21 * _gb, cantidad: 6240),
        ResumenCategoria(categoria: Categoria.videos, bytes: 34 * _gb, cantidad: 312),
        ResumenCategoria(categoria: Categoria.audio, bytes: 3 * _gb, cantidad: 845),
        ResumenCategoria(categoria: Categoria.documentos, bytes: 180 * _mb, cantidad: 41, parcial: true),
        ResumenCategoria(categoria: Categoria.descargas, bytes: 4 * _gb, cantidad: 96, parcial: true),
      ];
  @override
  Future<List<ArchivoMedio>> archivosGrandes(int minBytes, {int limite = 300}) async => [
        _a(1, 'VID_20250814_cumpleaños.mp4', 2 * _gb + 300 * _mb, TipoMedio.video, DateTime(2025, 8, 14)),
        _a(2, 'VID_20260102_playa.mp4', 1 * _gb + 120 * _mb, TipoMedio.video, DateTime(2026, 1, 2)),
        _a(3, 'Grabación de pantalla.mp4', 640 * _mb, TipoMedio.video, DateTime(2026, 10, 3)),
        _a(4, 'Podcast episodio 42.mp3', 310 * _mb, TipoMedio.audio, DateTime(2026, 5, 20)),
        _a(5, 'VID_20260920_concierto.mp4', 280 * _mb, TipoMedio.video, DateTime(2026, 9, 20)),
        _a(6, 'Manual de servicio.pdf', 145 * _mb, TipoMedio.documento, DateTime(2026, 3, 11)),
        _a(7, 'PANO_20260704.jpg', 112 * _mb, TipoMedio.imagen, DateTime(2026, 7, 4)),
      ];
  @override
  Future<List<ArchivoMedio>> capturas() async => [
        for (var i = 0; i < 9; i++) _a(100 + i, 'Screenshot_$i.png', 900 * 1024, TipoMedio.imagen, DateTime(2026, 11, 1 + i)),
        for (var i = 0; i < 14; i++) _a(200 + i, 'Screenshot_b$i.png', 800 * 1024, TipoMedio.imagen, DateTime(2026, 10, 1 + i)),
        for (var i = 0; i < 6; i++) _a(300 + i, 'Screenshot_c$i.png', 700 * 1024, TipoMedio.imagen, DateTime(2026, 8, 1 + i)),
      ];
  @override
  Future<List<ArchivoMedio>> videosAnteriores(DateTime antesDe) async =>
      [_a(1, 'VID_20250814_cumpleaños.mp4', 2 * _gb, TipoMedio.video, DateTime(2025, 8, 14))];
  @override
  Future<List<ArchivoMedio>> imagenes() async => _fotos;
  @override
  Future<List<int>?> miniatura(String uri, int lado) async => _bmp(uri.hashCode);
  @override
  Future<List<ArchivoMedio>> borrar(List<ArchivoMedio> archivos) async => archivos;
  @override
  Future<void> abrir(ArchivoMedio archivo) async {}

  @override
  Future<List<ArchivoMedio>> whatsapp() async => whatsappEjemplo();
}

class _Apps implements ServicioApps {
  @override
  Future<bool> tieneAccesoUso() async => true;
  @override
  Future<void> abrirAjustesAccesoUso() async {}
  @override
  Future<void> abrirInfoApp(String paquete) async {}
  @override
  Future<bool> desinstalar(String paquete) async => true;
  @override
  Future<List<UsoApp>> juegos() async => const [
        UsoApp(paquete: 'h', nombre: 'Juego de carreras', tiempoPrimerPlanoMs: 0),
        UsoApp(paquete: 'j', nombre: 'Batalla en línea', tiempoPrimerPlanoMs: 0),
      ];
  @override
  Future<List<UsoApp>> uso(DateTime desde) async => const [
        UsoApp(paquete: 'a', nombre: 'Mensajes', tiempoPrimerPlanoMs: 96 * 60000, bytesApp: 1 * _gb + 400 * _mb, bytesCache: 900 * _mb),
        UsoApp(paquete: 'b', nombre: 'Videos', tiempoPrimerPlanoMs: 71 * 60000, bytesApp: 820 * _mb, bytesCache: 1 * _gb + 200 * _mb),
        UsoApp(paquete: 'c', nombre: 'Navegador', tiempoPrimerPlanoMs: 44 * 60000, bytesApp: 610 * _mb, bytesCache: 640 * _mb),
        UsoApp(paquete: 'd', nombre: 'Música', tiempoPrimerPlanoMs: 32 * 60000, bytesApp: 2 * _gb, bytesCache: 410 * _mb),
        UsoApp(paquete: 'e', nombre: 'Mapas', tiempoPrimerPlanoMs: 18 * 60000, bytesApp: 350 * _mb, bytesCache: 260 * _mb),
        UsoApp(paquete: 'f', nombre: 'Correo', tiempoPrimerPlanoMs: 9 * 60000, bytesApp: 290 * _mb, bytesCache: 120 * _mb),
        UsoApp(paquete: 'g', nombre: 'Cámara', tiempoPrimerPlanoMs: 4 * 60000, bytesApp: 120 * _mb),
        UsoApp(paquete: 'h', nombre: 'Juego de carreras', tiempoPrimerPlanoMs: 0, bytesApp: 1 * _gb + 600 * _mb),
        UsoApp(paquete: 'i', nombre: 'Editor de video', tiempoPrimerPlanoMs: 0, bytesApp: 480 * _mb),
      ];
}

class _Permisos implements ServicioPermisos {
  @override
  Future<EstadoPermiso> estadoMedios() async => EstadoPermiso.concedido;
  @override
  Future<EstadoPermiso> pedirMedios() async => EstadoPermiso.concedido;
  @override
  Future<void> abrirAjustesApp() async {}
}

class _Revision implements ServicioRevision {
  @override
  Future<EstadoSistema> estado() async => EstadoSistema(
        animaciones: const [1, 1, 1],
        ahorroBateria: false,
        termico: 0,
        fondoAnimado: true,
        parcheSeguridad: DateTime(2026, 4, 5),
        encendido: const Duration(days: 12),
        desarrollador: false,
        puedeEscribir: false,
      );
  @override
  Future<bool> fijarAnimaciones(double escala) async => false;
  @override
  Future<void> abrirAjuste(AjusteSistema ajuste) async {}

  @override
  Future<void> mantenerPantallaEncendida(bool si) async {}
}

class _Rendimiento implements ServicioRendimiento {
  final _desactivadas = <String>{'com.miui.analytics'};
  @override
  Future<EstadoRendimiento> estado() async => const EstadoRendimiento(
        termico: EstadoTermico.normal,
        presionTermica: 0.38,
        nucleos: [
          Nucleo(actualMhz: 1100, maxMhz: 2000), Nucleo(actualMhz: 600, maxMhz: 2000), Nucleo(actualMhz: 1500, maxMhz: 2000),
          Nucleo(actualMhz: 900, maxMhz: 2000), Nucleo(actualMhz: 2300, maxMhz: 2850), Nucleo(actualMhz: 1700, maxMhz: 2850),
          Nucleo(), Nucleo(actualMhz: 3050, maxMhz: 3050),
        ],
        temperaturaBateria: 33.1,
        encendidoDesde: Duration(days: 2, hours: 4),
      );
  @override
  Future<ListasPaquetes?> listas() async {
    const todas = {'com.facebook.appmanager', 'com.facebook.services', 'com.facebook.system', 'com.miui.analytics',
      'com.miui.msa.global', 'com.mi.globalbrowser', 'com.google.android.apps.tachyon', 'com.netflix.partner.activation'};
    return ListasPaquetes(
      activas: todas.difference(_desactivadas), desactivadas: {..._desactivadas}, todas: todas, usuario: const {'com.ejemplo.juego'});
  }
  @override
  Future<bool> accion(AccionPaquete accion, String paquete) async => true;
  @override
  Future<Map<String, bool>?> segundoPlano(List<String> paquetes) async => {for (final p in paquetes) p: false};

  @override
  Future<String?> leerNoMolestar() async => '0';
  @override
  Future<bool> noMolestar(String modo) async => true;
  @override
  Future<ResolucionPantalla?> leerResolucion() async => const ResolucionPantalla(ancho: 1080, alto: 2400, densidad: 420);
  @override
  Future<bool> fijarResolucion(String tamano, String densidad) async => true;
  @override
  Future<bool> abrirApp(String paquete) async => true;
}

class _Benchmark implements ServicioBenchmark {
  @override
  Future<int> cpuUnNucleo(Duration d) async => 412 * 100 * d.inMilliseconds;
  @override
  Future<int> cpuMultinucleo(Duration d) async => 2650 * 100 * d.inMilliseconds;
  @override
  Future<double> memoria(Duration d) async => 14.2;
  @override
  Future<(double, int)?> almacenamiento() async => (1240.0, 5800);
}

class _Cache implements ServicioCache {
  @override
  Future<EstadoShizuku> estado() async => const EstadoShizuku(instalado: true, activo: true, permitido: true);
  @override
  Future<bool> pedirPermiso() async => true;
  @override
  Future<bool> borrarTodo() async => true;
  @override
  Future<ResultadoComando> ejecutar(ComandoShizuku comando) async =>
      const ResultadoComando(ok: true, duracion: Duration(seconds: 3));
  @override
  Future<Map<String, String?>?> leerAjustes(List<String> claves) async =>
      {for (final c in claves) c: c.contains('animation') ? '1.0' : (c.contains('peak') ? '120' : null)};
  @override
  Future<bool> escribirAjuste(String clave, String? valor) async => true;
  @override
  Future<bool> modoJuego(String paquete, String modo) async => true;
  @override
  Future<void> abrirShizuku({required bool instalado}) async {}
}

class _Actualizaciones implements ServicioActualizaciones {
  @override
  Future<(String, String)> versionActual() async => ('1.1.0', '2');
  @override
  Future<EstadoActualizacion> buscar() async => const EstadoActualizacion(disponible: false, desdePlay: true);
  @override
  Future<bool> actualizar() async => true;
  @override
  Future<ResultadoInstalacion> descargarEInstalar(EstadoActualizacion e, {void Function(double)? progreso}) async =>
      ResultadoInstalacion.iniciada;
  @override
  Future<void> abrirPaginaVersiones() async {}
}

class _Ejecutor implements EjecutorAnalisis {
  @override
  Stream<Object> analizar(List<ArchivoMedio> imagenes, {int umbral = 6}) async* {
    yield ResultadoDuplicados(
      exactos: [
        GrupoDuplicados(archivos: [_fotos[0], _fotos[1]], exacto: true, conservar: _fotos[0]),
        GrupoDuplicados(archivos: [_fotos[2], _fotos[3], _fotos[4]], exacto: true, conservar: _fotos[2]),
      ],
      parecidas: [
        GrupoDuplicados(archivos: [_fotos[5], _fotos[6], _fotos[7], _fotos[8]], exacto: false, conservar: _fotos[5]),
      ],
      analizadas: 6240,
    );
  }
}

void main() {
  final q = Uri.base.queryParameters;
  final ahora = DateTime.now();
  final historial = HistorialEnMemoria([
    RegistroLimpieza(fecha: DateTime(ahora.year, ahora.month - 3, 8), bytes: 1 * _gb, cantidad: 12, origen: OrigenLimpieza.archivosGrandes),
    RegistroLimpieza(fecha: DateTime(ahora.year, ahora.month - 2, 15), bytes: 600 * _mb, cantidad: 140, origen: OrigenLimpieza.capturas),
    RegistroLimpieza(fecha: DateTime(ahora.year, ahora.month - 1, 3), bytes: 2 * _gb, cantidad: 3, origen: OrigenLimpieza.videosAntiguos),
    RegistroLimpieza(fecha: DateTime(ahora.year, ahora.month, 2), bytes: 450 * _mb, cantidad: 38, origen: OrigenLimpieza.duplicados),
  ]);
  final contenedor = ProviderContainer(overrides: [
    servicioDispositivoProvider.overrideWithValue(_Dispositivo()),
    servicioMediosProvider.overrideWithValue(_Medios()),
    servicioAppsProvider.overrideWithValue(_Apps()),
    servicioPermisosProvider.overrideWithValue(_Permisos()),
    ejecutorAnalisisProvider.overrideWithValue(_Ejecutor()),
    servicioRevisionProvider.overrideWithValue(_Revision()),
    servicioCacheProvider.overrideWithValue(_Cache()),
    servicioActualizacionesProvider.overrideWithValue(_Actualizaciones()),
    servicioRendimientoProvider.overrideWithValue(_Rendimiento()),
    servicioBenchmarkProvider.overrideWithValue(_Benchmark()),
    repoHistorialProvider.overrideWithValue(historial),
    repoAjustesProvider.overrideWithValue(AjustesEnMemoria(Ajustes(
      introVista: q['intro'] != '1',
      tema: q['tema'] == 'claro' ? ModoTema.claro : ModoTema.oscuro,
      modoGuiado: q['guiado'] == '1',
      acento: Acento.values.asNameMap()[q['acento']] ?? Acento.verde,
      resolucionJuego: 0.75,
      historialBateria: true,
      benchmarks: [
        ResultadoBenchmark(fecha: DateTime(2026, 12, 7, 10, 30), cpuUnNucleo: 412, cpuMultinucleo: 2650, memoriaGbs: 14.2,
            escrituraMbs: 1240, aleatoriaIops: 5800),
        ResultadoBenchmark(fecha: DateTime(2026, 12, 6, 21, 5), cpuUnNucleo: 405, cpuMultinucleo: 2310, memoriaGbs: 13.9,
            escrituraMbs: 980, aleatoriaIops: 4100),
      ],
    ))),
    pestanaProvider.overrideWith(() => PestanaNotifier(int.tryParse(q['tab'] ?? '0') ?? 0)),
  ]);
  final navegador = GlobalKey<NavigatorState>();
  final escalaTexto = double.tryParse(q['texto'] ?? '') ?? 1;
  runApp(UncontrolledProviderScope(
    container: contenedor,
    child: Builder(
      builder: (ctx) => MediaQuery(
        data: MediaQueryData.fromView(View.of(ctx)).copyWith(textScaler: TextScaler.linear(escalaTexto)),
        child: OptimoApp(navigatorKey: navegador),
      ),
    ),
  ));
  final ruta = switch (q['ruta']) {
    'grandes' => const GrandesPage(),
    'duplicados' => const DuplicadosPage(),
    'categorias' => const CategoriasPage(),
    'capturas' => const MesesPage.capturas(),
    'revision' => const RevisionPage(),
    'mantenimiento' => const MantenimientoPage(),
    'soporte' => const SoportePage(),
    'sistema' => const SistemaPage(),
    'asistente' => const AsistentePage(),
    'desarrollador' => const DesarrolladorPage(),
    'bateria' => const BateriaPage(),
    'pantalla' => const PantallaPage(),
    'bateria-fondo' => const MantenimientoBateriaPage(),
    'medir' => const MedicionBateriaPage(),
    'pixeles' => const ReparadorPixelesPage(),
    'rendimiento' => const RendimientoPage(),
    'benchmark' => const BenchmarkPage(),
    'debloat' => const DebloatPage(),
    'juegos' => const LanzadorJuegosPage(),
    'whatsapp' => const WhatsappPage(),
    'historial-bateria' => const HistorialBateriaPage(),
    _ => null,
  };
  if (ruta != null) {
    if (q['ruta'] == 'duplicados') unawaited(contenedor.read(analisisProvider.notifier).iniciar());
    if (q['ruta'] == 'mantenimiento') unawaited(contenedor.read(mantenimientoProvider.notifier).analizar());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      navegador.currentState?.push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => ruta));
    });
  }
}

/// Historial de ejemplo: [dias] días, una muestra cada 15 min, baja 4 %/h y carga de noche.
String historialEjemplo(DateTime fin, {int dias = 3}) {
  final b = StringBuffer();
  var nivel = 80;
  var cargando = false;
  for (var t = fin.subtract(Duration(days: dias)); t.isBefore(fin); t = t.add(const Duration(minutes: 15))) {
    if (t.hour == 23 && t.minute == 0) cargando = true;
    if (cargando && nivel >= 100) cargando = false;
    if (cargando) {
      nivel = (nivel + 5).clamp(0, 100);
    } else if (t.minute % 15 == 0) {
      nivel = (nivel - 1).clamp(5, 100);
    }
    final temp = cargando ? 345 : 305 + (t.hour % 6) * 5;
    b.writeln('${t.millisecondsSinceEpoch},$nivel,$temp,${cargando ? 1 : 0}');
  }
  return b.toString();
}

/// Archivos de WhatsApp de ejemplo.
List<ArchivoMedio> whatsappEjemplo() {
  const m = 'Android/media/com.whatsapp/WhatsApp/Media';
  ArchivoMedio a(int id, String carpeta, int tamano, DateTime fecha, TipoMedio tipo) => ArchivoMedio(
      id: id, uri: 'content://wa/$id', nombre: 'wa_$id', tamano: tamano, fecha: fecha, tipo: tipo, carpeta: '$m/$carpeta/');
  const mb = 1024 * 1024;
  return [
    for (var i = 0; i < 6; i++) a(500 + i, 'WhatsApp Video', (60 - i * 8) * mb, DateTime(2025, 3 + i, 4), TipoMedio.video),
    for (var i = 0; i < 3; i++) a(520 + i, 'WhatsApp Video/Sent', (40 - i * 10) * mb, DateTime(2026, 8, 2 + i), TipoMedio.video),
    for (var i = 0; i < 8; i++) a(540 + i, 'WhatsApp Images', (3 + i % 3) * mb, DateTime(2026, 1 + i, 10), TipoMedio.imagen),
    for (var i = 0; i < 4; i++) a(560 + i, 'WhatsApp Voice Notes/2026${40 + i}', mb ~/ 2, DateTime(2026, 10, 1 + i), TipoMedio.audio),
    a(580, 'WhatsApp Animated Gifs', 2 * mb, DateTime(2026, 2, 1), TipoMedio.video),
    a(581, 'WhatsApp Stickers', mb ~/ 10, DateTime(2026, 2, 1), TipoMedio.imagen),
  ];
}
