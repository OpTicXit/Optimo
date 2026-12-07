import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import '../domain/logica/debloat.dart';
import '../domain/logica/juego.dart';
import '../domain/logica/rendimiento.dart';
import '../domain/servicios.dart';
import 'cache_y_actualizaciones.dart' show canalShizuku;
import 'canales.dart' show canalAcciones, canalDispositivo;

class ServicioRendimientoCanal implements ServicioRendimiento {
  @override
  Future<EstadoRendimiento> estado() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('rendimiento') ?? {};
    final nucleos = (m['nucleos'] as List?) ?? const [];
    return EstadoRendimiento(
      termico: estadoTermico((m['termico'] as num?)?.toInt()),
      presionTermica: (m['margen'] as num?)?.toDouble(),
      nucleos: [
        for (final n in nucleos.cast<Map<Object?, Object?>>())
          Nucleo(actualMhz: (n['actual'] as num?)?.toInt(), maxMhz: (n['max'] as num?)?.toInt()),
      ],
      temperaturaBateria: (m['tempBateria'] as num?)?.toDouble(),
      encendidoDesde: m['encendidoMs'] == null ? null : Duration(milliseconds: (m['encendidoMs'] as num).toInt()),
    );
  }

  @override
  Future<ListasPaquetes?> listas() async {
    final m = await canalShizuku.invokeMapMethod<String, Object?>('listasPaquetes');
    if (m == null) return null;
    Set<String> l(String k) => leerListaPaquetes((m[k] as String?) ?? '');
    return ListasPaquetes(activas: l('activas'), desactivadas: l('desactivadas'), todas: l('todas'), usuario: l('usuario'));
  }

  @override
  Future<bool> accion(AccionPaquete accion, String paquete) async =>
      await canalShizuku.invokeMethod<bool>('accionPaquete', {'accion': accion.name, 'paquete': paquete}) ?? false;

  @override
  Future<Map<String, bool>?> segundoPlano(List<String> paquetes) async =>
      (await canalShizuku.invokeMapMethod<String, bool>('segundoPlano', {'paquetes': paquetes}));

  @override
  Future<String?> leerNoMolestar() => canalShizuku.invokeMethod<String>('leerNoMolestar');

  @override
  Future<bool> noMolestar(String modo) async => await canalShizuku.invokeMethod<bool>('noMolestar', {'modo': modo}) ?? false;

  @override
  Future<ResolucionPantalla?> leerResolucion() async {
    final m = await canalShizuku.invokeMapMethod<String, String?>('leerResolucion');
    if (m == null) return null;
    return leerResolucionWm(m['tamano'] ?? '', m['densidad'] ?? '');
  }

  @override
  Future<bool> fijarResolucion(String tamano, String densidad) async =>
      await canalShizuku.invokeMethod<bool>('fijarResolucion', {'tamano': tamano, 'densidad': densidad}) ?? false;

  @override
  Future<bool> abrirApp(String paquete) async => await canalAcciones.invokeMethod<bool>('abrirApp', {'paquete': paquete}) ?? false;
}

// --- Benchmark (Dart puro en isolates: no bloquea la interfaz) ---

/// Trabajo de enteros y decimales que el compilador no puede saltarse. Devuelve operaciones hechas.
int trabajoCpu(int ms) {
  final reloj = Stopwatch()..start();
  var x = 0x2545F491;
  var acumulado = 0.0;
  var operaciones = 0;
  while (reloj.elapsedMilliseconds < ms) {
    for (var i = 0; i < 20000; i++) {
      x ^= (x << 13) & 0xFFFFFFFF;
      x ^= x >> 17;
      x ^= (x << 5) & 0xFFFFFFFF;
      acumulado += (x & 1023) * 1.0001;
    }
    operaciones += 20000;
  }
  // usa el resultado para que no se descarte el cálculo
  return acumulado.isNaN ? 0 : operaciones;
}

/// Bytes copiados por segundo entre dos bloques de [mb] MB.
double trabajoMemoria(int ms, {int mb = 32}) {
  final a = Uint8List(mb * 1024 * 1024)..fillRange(0, mb * 1024 * 1024, 7);
  final b = Uint8List(mb * 1024 * 1024);
  final reloj = Stopwatch()..start();
  var copiados = 0;
  while (reloj.elapsedMilliseconds < ms) {
    b.setAll(0, a);
    copiados += a.length;
  }
  return copiados / (reloj.elapsedMicroseconds / 1e6);
}

/// Escritura secuencial (MB/s) y aleatoria de 4 KB (operaciones/s) en [ruta]. Borra el archivo al terminar.
(double, int) trabajoAlmacenamiento(String ruta, {int mbSecuencial = 128, int msAleatoria = 3000}) {
  final archivo = File(ruta);
  final bloque = Uint8List(4 * 1024 * 1024);
  final azar = Random(42);
  for (var i = 0; i < bloque.length; i += 64) {
    bloque[i] = azar.nextInt(256);
  }
  try {
    final raf = archivo.openSync(mode: FileMode.write);
    final reloj = Stopwatch()..start();
    for (var escrito = 0; escrito < mbSecuencial; escrito += 4) {
      raf.writeFromSync(bloque);
    }
    raf.flushSync(); // fuerza la escritura real, no solo a la memoria
    final secuencial = mbSecuencial / (reloj.elapsedMicroseconds / 1e6);

    final tamano = mbSecuencial * 1024 * 1024;
    final pequeno = Uint8List(4096);
    var operaciones = 0;
    reloj.reset();
    while (reloj.elapsedMilliseconds < msAleatoria) {
      raf.setPositionSync(azar.nextInt(tamano ~/ 4096) * 4096);
      raf.writeFromSync(pequeno);
      operaciones++;
      if (operaciones % 16 == 0) raf.flushSync();
    }
    raf.flushSync();
    final aleatoria = (operaciones / (reloj.elapsedMicroseconds / 1e6)).round();
    raf.closeSync();
    return (secuencial, aleatoria);
  } finally {
    if (archivo.existsSync()) archivo.deleteSync();
  }
}

class ServicioBenchmarkDart implements ServicioBenchmark {
  @override
  Future<int> cpuUnNucleo(Duration d) => Isolate.run(() => trabajoCpu(d.inMilliseconds));

  @override
  Future<int> cpuMultinucleo(Duration d) async {
    final ms = d.inMilliseconds;
    final hilos = Platform.numberOfProcessors.clamp(1, 16);
    final r = await Future.wait([for (var i = 0; i < hilos; i++) Isolate.run(() => trabajoCpu(ms))]);
    return r.reduce((a, b) => a + b);
  }

  @override
  Future<double> memoria(Duration d) async {
    final ms = d.inMilliseconds;
    return await Isolate.run(() => trabajoMemoria(ms)) / 1e9;
  }

  @override
  Future<(double, int)?> almacenamiento() async {
    final dir = await getTemporaryDirectory();
    final libre = await _libre(dir.path);
    if (libre != null && libre < 1024 * 1024 * 1024) return null; // sin 1 GB libre no se mide
    final ruta = '${dir.path}/optimo_benchmark.tmp';
    return Isolate.run(() => trabajoAlmacenamiento(ruta));
  }

  Future<int?> _libre(String ruta) async {
    try {
      final m = await canalDispositivo.invokeMapMethod<String, Object?>('almacenamiento');
      return (m?['libre'] as num?)?.toInt();
    } catch (_) {
      return null;
    }
  }
}
