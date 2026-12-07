import 'dart:async';

import 'package:optimo/data/almacen_local.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/analizador.dart';
import 'package:optimo/domain/logica/bateria_salud.dart';
import 'package:optimo/domain/logica/juego.dart';
import 'package:optimo/domain/logica/pantalla.dart';
import 'package:optimo/domain/logica/rendimiento.dart';
import 'package:optimo/domain/servicios.dart';

const gb = 1024 * 1024 * 1024, mb = 1024 * 1024;

class DispositivoFalso implements ServicioDispositivo {
  DispositivoFalso({this.sdk = 35});
  final int sdk;
  int ramDisponible = 3 * gb;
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
  Future<Almacenamiento> almacenamiento() async => const Almacenamiento(total: 128 * gb, libre: 32 * gb);
  @override
  Future<Memoria> memoria() async => Memoria(total: 8 * gb, disponible: ramDisponible, baja: false);
  @override
  Future<Bateria> bateria() async => const Bateria(
        nivel: 76,
        temperaturaC: 31.5,
        salud: SaludBateria.buena,
        estado: EstadoCarga.cargando,
        conectado: 'usb',
        voltajeMv: 4123,
        tecnologia: 'Li-ion',
        ciclos: 212,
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
  Future<InfoDispositivo> info() async => InfoDispositivo(
        fabricante: 'Google',
        modelo: 'Pixel 8',
        android: '16',
        sdk: sdk,
        abi: 'arm64-v8a',
        pantalla: '1080 × 2400',
      );

  bool historialActivo = false;
  String historial = '';
  @override
  Future<String> historialBateria() async => historialActivo ? historial : '';
  @override
  Future<void> activarHistorialBateria(bool si) async {
    historialActivo = si;
    if (!si) historial = '';
  }

  String? error;
  @override
  Future<String?> ultimoError() async {
    final e = error;
    error = null;
    return e;
  }
}

ArchivoMedio archivo(int id, {int tamano = 10 * mb, TipoMedio tipo = TipoMedio.imagen, DateTime? fecha}) =>
    ArchivoMedio(
      id: id,
      uri: 'content://media/external/${tipo.name}/$id',
      nombre: '${tipo.name}_$id',
      tamano: tamano,
      fecha: fecha ?? DateTime(2026, 6, 1 + id % 27),
      tipo: tipo,
      ancho: 1000,
      alto: 1000,
    );

class MediosFalso implements ServicioMedios {
  MediosFalso({List<ArchivoMedio>? grandes, this.aceptarBorrado = true})
      : grandesLista = grandes ??
            [
              archivo(1, tamano: 900 * mb, tipo: TipoMedio.video),
              archivo(2, tamano: 300 * mb, tipo: TipoMedio.video),
              archivo(3, tamano: 150 * mb, tipo: TipoMedio.documento),
            ];
  final List<ArchivoMedio> grandesLista;
  bool aceptarBorrado;
  final borrados = <ArchivoMedio>[];

  @override
  Future<List<ResumenCategoria>> categorias() async => const [
        ResumenCategoria(categoria: Categoria.fotos, bytes: 20 * gb, cantidad: 5000),
        ResumenCategoria(categoria: Categoria.videos, bytes: 30 * gb, cantidad: 300),
        ResumenCategoria(categoria: Categoria.audio, bytes: 2 * gb, cantidad: 400),
        ResumenCategoria(categoria: Categoria.documentos, bytes: 100 * mb, cantidad: 12, parcial: true),
        ResumenCategoria(categoria: Categoria.descargas, bytes: 3 * gb, cantidad: 80, parcial: true),
      ];
  @override
  Future<List<ArchivoMedio>> archivosGrandes(int minBytes, {int limite = 300}) async =>
      [for (final a in grandesLista) if (a.tamano >= minBytes && !borrados.contains(a)) a];
  @override
  Future<List<ArchivoMedio>> capturas() async => [
        for (var i = 0; i < 4; i++) archivo(100 + i, tamano: mb, fecha: DateTime(2026, 11, i + 1)),
        archivo(110, tamano: mb, fecha: DateTime(2026, 9, 3)),
      ].where((a) => !borrados.contains(a)).toList();
  @override
  Future<List<ArchivoMedio>> videosAnteriores(DateTime antesDe) async =>
      [archivo(200, tipo: TipoMedio.video, tamano: 500 * mb, fecha: DateTime(2025, 1, 5))];
  @override
  Future<List<ArchivoMedio>> imagenes() async => [for (var i = 0; i < 6; i++) archivo(300 + i)];
  @override
  Future<List<int>?> miniatura(String uri, int lado) async => null;
  @override
  Future<List<ArchivoMedio>> borrar(List<ArchivoMedio> archivos) async {
    if (!aceptarBorrado) return const [];
    borrados.addAll(archivos);
    return archivos;
  }

  @override
  Future<void> abrir(ArchivoMedio archivo) async {}

  @override
  Future<List<ArchivoMedio>> whatsapp() async => whatsappEjemplo().where((a) => !borrados.contains(a)).toList();
}

class AppsFalso implements ServicioApps {
  AppsFalso({this.acceso = false});
  bool acceso;
  var ajustesAbiertos = 0;
  final infoAbierta = <String>[];
  @override
  Future<bool> tieneAccesoUso() async => acceso;
  @override
  Future<void> abrirAjustesAccesoUso() async => ajustesAbiertos++;
  @override
  Future<void> abrirInfoApp(String paquete) async => infoAbierta.add(paquete);
  final desinstaladas = <String>[];
  @override
  Future<List<UsoApp>> juegos() async => const [
        UsoApp(paquete: 'com.ejemplo.juego', nombre: 'Juego', tiempoPrimerPlanoMs: 0),
        UsoApp(paquete: 'com.ejemplo.carreras', nombre: 'Carreras', tiempoPrimerPlanoMs: 0),
      ];

  /// Paquetes en los que el usuario toca "Cancelar" en el diálogo del sistema.
  final cancelar = <String>{};
  @override
  Future<bool> desinstalar(String paquete) async {
    if (cancelar.contains(paquete)) return false;
    desinstaladas.add(paquete);
    return true;
  }
  var llamadasUso = 0;
  @override
  Future<List<UsoApp>> uso(DateTime desde) async {
    llamadasUso++;
    return _uso();
  }

  List<UsoApp> _uso() => [
        for (final a in const [
          UsoApp(paquete: 'com.ejemplo.chat', nombre: 'Chat', tiempoPrimerPlanoMs: 95 * 60000, bytesApp: 200 * mb,
              bytesCache: cache),
          UsoApp(paquete: 'com.ejemplo.video', nombre: 'Videos', tiempoPrimerPlanoMs: 140 * 60000, bytesApp: 900 * mb),
          UsoApp(paquete: 'com.ejemplo.mapas', nombre: 'Mapas', tiempoPrimerPlanoMs: 10 * 60000),
          UsoApp(paquete: 'com.ejemplo.juego', nombre: 'Juego', tiempoPrimerPlanoMs: 0, bytesApp: 2 * 1024 * mb),
          UsoApp(paquete: 'com.ejemplo.banco', nombre: 'Banco', tiempoPrimerPlanoMs: 0, bytesApp: 300 * mb),
        ])
          if (!desinstaladas.contains(a.paquete))
            UsoApp(
              paquete: a.paquete,
              nombre: a.nombre,
              tiempoPrimerPlanoMs: a.tiempoPrimerPlanoMs,
              bytesApp: a.bytesApp,
              bytesCache: a.paquete == 'com.ejemplo.chat' ? cacheActual : null,
            ),
      ];

  static const cache = 600 * mb;
  int cacheActual = cache;
}

class PermisosFalso implements ServicioPermisos {
  PermisosFalso([this.estado = EstadoPermiso.concedido, this.alPedir = EstadoPermiso.concedido]);
  EstadoPermiso estado;
  EstadoPermiso alPedir;
  var pedidos = 0;
  @override
  Future<EstadoPermiso> estadoMedios() async => estado;
  @override
  Future<EstadoPermiso> pedirMedios() async {
    pedidos++;
    return estado = alPedir;
  }

  @override
  Future<void> abrirAjustesApp() async {}
}

/// Ejecuta el análisis real (en el mismo isolate) con una fuente falsa.
class EjecutorFalso implements EjecutorAnalisis {
  EjecutorFalso(this.fuente);
  final FuenteAnalisis fuente;
  @override
  Stream<Object> analizar(List<ArchivoMedio> imagenes, {int umbral = 6}) {
    final c = StreamController<Object>();
    analizarDuplicados(imagenes, fuente, umbral: umbral, progreso: c.add).then((r) {
      c.add(r);
      c.close();
    });
    return c.stream;
  }
}

/// 300 y 301 son copias exactas; 302 es parecida a 300; el resto, distintas.
class FuenteFalsa implements FuenteAnalisis {
  @override
  Future<String?> huella(String uri) async => uri.endsWith('/300') || uri.endsWith('/301') ? 'igual' : uri;
  @override
  Future<List<int>?> grises(String uri, int ancho, int alto) async {
    final id = int.parse(uri.split('/').last);
    if (id <= 302) return [for (var y = 0; y < 8; y++) for (var x = 0; x < 9; x++) 255 - x * 28 + (id == 302 ? (x == 3 ? 20 : 0) : 0)];
    // patrones muy distintos entre sí
    return [for (var i = 0; i < 72; i++) ((i * (id * 37 + 11)) % 251)];
  }
}

HistorialEnMemoria historialVacio() => HistorialEnMemoria();

class RevisionFalsa implements ServicioRevision {
  RevisionFalsa({this.puedeEscribir = false, this.escala = 1});
  bool puedeEscribir;
  double escala;
  final abiertos = <AjusteSistema>[];
  @override
  Future<EstadoSistema> estado() async => EstadoSistema(
        animaciones: [escala, escala, escala],
        ahorroBateria: true,
        termico: 0,
        fondoAnimado: false,
        parcheSeguridad: DateTime(2026, 10, 1),
        encendido: const Duration(days: 2),
        desarrollador: false,
        puedeEscribir: puedeEscribir,
      );
  @override
  Future<bool> fijarAnimaciones(double e) async {
    if (!puedeEscribir) return false;
    escala = e;
    return true;
  }

  @override
  Future<void> abrirAjuste(AjusteSistema ajuste) async => abiertos.add(ajuste);

  bool pantallaEncendida = false;

  @override
  Future<void> mantenerPantallaEncendida(bool si) async => pantallaEncendida = si;
}

class CacheFalsa implements ServicioCache {
  CacheFalsa(this.apps, {this.estadoInicial = const EstadoShizuku(instalado: true, activo: true, permitido: true)});
  final AppsFalso apps;
  DispositivoFalso? dispositivo;
  RevisionFalsa? revision;
  final ejecutados = <ComandoShizuku>[];

  /// Ajustes del sistema simulados (como los dejó el fabricante).
  final sistema = <String, String?>{
    'global:animator_duration_scale': '1.0',
    'global:transition_animation_scale': '1.0',
    'global:window_animation_scale': '1.0',
    'global:mobile_data_always_on': '1',
    'global:private_dns_mode': 'opportunistic',
    'global:low_power': '0',
    'system:peak_refresh_rate': '120',
  };
  final escritos = <String>[];
  final modos = <String, String>{};

  @override
  Future<Map<String, String?>?> leerAjustes(List<String> claves) async =>
      estadoInicial.permitido ? {for (final c in claves) c: sistema[c]} : null;

  @override
  Future<bool> escribirAjuste(String clave, String? valor) async {
    if (!estadoInicial.permitido) return false;
    escritos.add('$clave=$valor');
    if (valor == null) {
      sistema.remove(clave);
    } else {
      sistema[clave] = valor;
    }
    return true;
  }

  @override
  Future<bool> modoJuego(String paquete, String modo) async {
    modos[paquete] = modo;
    return true;
  }

  @override
  Future<ResultadoComando> ejecutar(ComandoShizuku c) async {
    if (!estadoInicial.permitido) return const ResultadoComando(ok: false, duracion: Duration.zero);
    ejecutados.add(c);
    switch (c) {
      case ComandoShizuku.borrarCaches:
        apps.cacheActual = 0;
      case ComandoShizuku.cerrarSegundoPlano:
        dispositivo?.ramDisponible += 1024 * mb;
      case ComandoShizuku.animaciones05:
        revision?.escala = 0.5;
      case ComandoShizuku.animaciones1:
        revision?.escala = 1;
      case ComandoShizuku.concederAjustes:
        revision?.puedeEscribir = true;
      case ComandoShizuku.optimizarApps:
        break;
    }
    return const ResultadoComando(ok: true, duracion: Duration(seconds: 2));
  }

  EstadoShizuku estadoInicial;
  var abierto = false;
  @override
  Future<EstadoShizuku> estado() async => estadoInicial;
  @override
  Future<bool> pedirPermiso() async {
    estadoInicial = const EstadoShizuku(instalado: true, activo: true, permitido: true);
    return true;
  }

  @override
  Future<bool> borrarTodo() async {
    apps.cacheActual = 0;
    return true;
  }

  @override
  Future<void> abrirShizuku({required bool instalado}) async => abierto = true;
}

class ActualizacionesFalsas implements ServicioActualizaciones {
  ActualizacionesFalsas({
    this.version = ('1.1.0', '2'),
    this.desdePlay = false,
    this.disponible = false,
    this.github = false,
    this.resultado = ResultadoInstalacion.iniciada,
  });
  (String, String) version;
  bool desdePlay, disponible, github;
  ResultadoInstalacion resultado;
  var paginaAbierta = 0, actualizada = 0, instaladas = 0;
  @override
  Future<(String, String)> versionActual() async => version;
  @override
  Future<EstadoActualizacion> buscar() async => EstadoActualizacion(
        disponible: disponible,
        desdePlay: desdePlay,
        origen: github ? OrigenActualizacion.github : null,
        version: github ? '1.3.0' : null,
        notas: github ? 'Actualizador integrado' : null,
        tamano: github ? 55 * 1024 * 1024 : null,
        urlApk: github ? 'https://example.invalid/optimo-1.3.0-github.apk' : null,
      );
  @override
  Future<ResultadoInstalacion> descargarEInstalar(EstadoActualizacion e, {void Function(double)? progreso}) async {
    for (final p in [0.25, 0.5, 1.0]) {
      progreso?.call(p);
    }
    instaladas++;
    return resultado;
  }

  @override
  Future<bool> actualizar() async {
    actualizada++;
    return true;
  }

  @override
  Future<void> abrirPaginaVersiones() async => paginaAbierta++;
}

class RendimientoFalso implements ServicioRendimiento {
  RendimientoFalso({this.permitido = true});
  bool permitido;
  final activas = <String>{'com.facebook.appmanager', 'com.samsung.android.bixby.agent', 'com.facebook.katana', 'com.ejemplo.chat',
    'com.ejemplo.juego', 'com.ejemplo.carreras', 'com.android.systemui'};
  final desactivadas = <String>{};
  final quitadas = <String>{};
  final usuario = <String>{'com.ejemplo.chat', 'com.ejemplo.juego', 'com.ejemplo.carreras', 'com.facebook.katana'};
  final restringidas = <String>{};
  final acciones = <String>[];
  EstadoTermico termico = EstadoTermico.leve;

  @override
  Future<EstadoRendimiento> estado() async => EstadoRendimiento(
        termico: termico,
        presionTermica: 0.62,
        nucleos: const [
          Nucleo(actualMhz: 1200, maxMhz: 2000),
          Nucleo(actualMhz: 1800, maxMhz: 2000),
          Nucleo(actualMhz: 2400, maxMhz: 3000),
          Nucleo(),
        ],
        temperaturaBateria: 33.5,
        encendidoDesde: const Duration(days: 9, hours: 3),
      );

  @override
  Future<ListasPaquetes?> listas() async => permitido
      ? ListasPaquetes(
          activas: {...activas},
          desactivadas: {...desactivadas},
          todas: {...activas, ...desactivadas, ...quitadas},
          usuario: {...usuario},
        )
      : null;

  @override
  Future<bool> accion(AccionPaquete accion, String paquete) async {
    if (!permitido) return false;
    acciones.add('${accion.name}:$paquete');
    switch (accion) {
      case AccionPaquete.desactivar:
        activas.remove(paquete);
        desactivadas.add(paquete);
      case AccionPaquete.activar:
        desactivadas.remove(paquete);
        activas.add(paquete);
      case AccionPaquete.quitar:
        if (usuario.contains(paquete)) return false;
        activas.remove(paquete);
        desactivadas.remove(paquete);
        quitadas.add(paquete);
      case AccionPaquete.restaurar:
        quitadas.remove(paquete);
        activas.add(paquete);
      case AccionPaquete.restringir:
        restringidas.add(paquete);
      case AccionPaquete.permitir:
        restringidas.remove(paquete);
      case AccionPaquete.compilarMaximo || AccionPaquete.compilarNormal:
        break;
    }
    return true;
  }

  @override
  Future<Map<String, bool>?> segundoPlano(List<String> paquetes) async =>
      permitido ? {for (final p in paquetes) p: restringidas.contains(p)} : null;

  String zen = '0';
  ResolucionPantalla resolucion = const ResolucionPantalla(ancho: 1080, alto: 2400, densidad: 420);
  final abiertas = <String>[];
  @override
  Future<String?> leerNoMolestar() async => zen;
  @override
  Future<bool> noMolestar(String modo) async {
    if (!permitido) return false;
    acciones.add('dnd:$modo');
    zen = {'off': '0', 'priority': '1', 'none': '2', 'alarms': '3'}[modo]!;
    return true;
  }

  @override
  Future<ResolucionPantalla?> leerResolucion() async => permitido ? resolucion : null;
  @override
  Future<bool> fijarResolucion(String tamano, String densidad) async {
    if (!permitido) return false;
    acciones.add('wm:$tamano:$densidad');
    final t = tamano.split('x');
    resolucion = ResolucionPantalla(
        ancho: resolucion.ancho,
        alto: resolucion.alto,
        densidad: resolucion.densidad,
        anchoActual: tamano == 'reset' ? null : int.parse(t[0]),
        altoActual: tamano == 'reset' ? null : int.parse(t[1]),
        densidadActual: densidad == 'reset' ? null : int.parse(densidad));
    return true;
  }

  @override
  Future<bool> abrirApp(String paquete) async {
    abiertas.add(paquete);
    return true;
  }
}

class BenchmarkFalso implements ServicioBenchmark {
  /// Rondas de la prueba de calentamiento: empieza fuerte y baja con el "calor".
  final rondasMulti = [4000, 4000, 3800, 3500, 3200, 3000, 2900, 2900];
  var llamadasMulti = 0;

  @override
  Future<int> cpuUnNucleo(Duration d) async => 50 * 100 * d.inMilliseconds;

  @override
  Future<int> cpuMultinucleo(Duration d) async {
    final v = rondasMulti[llamadasMulti.clamp(0, rondasMulti.length - 1)];
    llamadasMulti++;
    return v * d.inMilliseconds;
  }

  @override
  Future<double> memoria(Duration d) async => 12.5;

  @override
  Future<(double, int)?> almacenamiento() async => (850.0, 4200);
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
