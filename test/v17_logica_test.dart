import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:optimo/data/rendimiento_canal.dart';
import 'package:optimo/domain/ajustes.dart';
import 'package:optimo/domain/logica/debloat.dart';
import 'package:optimo/domain/logica/rendimiento.dart';

void main() {
  group('debloat', () {
    test('cada app de la lista también está en la lista cerrada de Kotlin', () {
      final kotlin = File('android/app/src/main/kotlin/com/opticxit/optimo/ShizukuHandler.kt').readAsStringSync();
      for (final a in appsPreinstaladas) {
        expect(kotlin, contains('"${a.paquete}"'), reason: a.paquete);
      }
    });

    test('sin paquetes repetidos ni apps críticas del sistema', () {
      final paquetes = appsPreinstaladas.map((a) => a.paquete).toList();
      expect(paquetes.toSet().length, paquetes.length);
      for (final critico in ['com.android.systemui', 'com.android.settings', 'com.android.phone', 'com.google.android.gms',
        'com.android.vending', 'com.google.android.inputmethod.latin']) {
        expect(paquetes, isNot(contains(critico)));
      }
    });

    test('lee la salida de pm list packages', () {
      expect(leerListaPaquetes('package:com.a.b\npackage:com.c.d\n\nbasura'), {'com.a.b', 'com.c.d'});
    });

    test('estado de cada app: activa, desactivada, quitada o ausente', () {
      final e = estadosCatalogo(
        activas: {'com.facebook.appmanager'},
        desactivadas: {'com.miui.analytics'},
        todasConQuitadas: {'com.facebook.appmanager', 'com.miui.analytics', 'com.samsung.android.voc'},
      );
      expect(e['com.facebook.appmanager'], EstadoPaquete.activa);
      expect(e['com.miui.analytics'], EstadoPaquete.desactivada);
      expect(e['com.samsung.android.voc'], EstadoPaquete.quitada);
      expect(e.containsKey('com.netflix.mediaclient'), isFalse);
    });
  });

  group('benchmark', () {
    test('puntos, cambio y texto del cambio con margen de ruido', () {
      expect(puntosCpu(300000, 1000), 3);
      expect(cambio(110, 100), closeTo(0.1, 1e-9));
      expect(textoCambio(0.1), '+10 %');
      expect(textoCambio(-0.2), '−20 %');
      expect(textoCambio(0.03), 'igual');
      expect(textoCambio(null), '');
    });

    test('el historial guarda los 10 más nuevos y sobrevive al guardado', () {
      ResultadoBenchmark r(int i) => ResultadoBenchmark(
          fecha: DateTime(2026, 12, i), cpuUnNucleo: i, cpuMultinucleo: i * 8, memoriaGbs: 10.5, escrituraMbs: i == 3 ? null : 500, aleatoriaIops: 3000);
      var h = <ResultadoBenchmark>[];
      for (var i = 1; i <= 12; i++) {
        h = agregarAlHistorial(h, r(i));
      }
      expect(h, hasLength(10));
      expect(h.first.cpuUnNucleo, 12);
      final a = Ajustes.fromJson(Ajustes(benchmarks: h, compilados: const {'com.juego'}).toJson());
      expect(a.benchmarks.first.cpuMultinucleo, 96);
      expect(a.benchmarks.last.escrituraMbs, isNull); // el del día 3
      expect(a.compilados, {'com.juego'});
    });

    test('las cargas de trabajo miden algo de verdad', () {
      expect(trabajoCpu(30), greaterThan(0));
      expect(trabajoMemoria(30, mb: 1), greaterThan(0));
      final dir = Directory.systemTemp.createTempSync('optimo');
      final (seq, iops) = trabajoAlmacenamiento('${dir.path}/b.tmp', mbSecuencial: 4, msAleatoria: 50);
      expect(seq, greaterThan(0));
      expect(iops, greaterThan(0));
      expect(File('${dir.path}/b.tmp').existsSync(), isFalse); // borra el archivo
      dir.deleteSync(recursive: true);
    });
  });

  group('calentamiento y térmico', () {
    test('rendimiento sostenido y veredicto', () {
      expect(sostenido([100, 100, 100]), isNull);
      expect(sostenido([100, 100, 95, 92, 90, 90]), closeTo(0.9067, 0.001));
      expect(veredictoCalor(0.9), VeredictoCalor.mantiene);
      expect(veredictoCalor(0.75), VeredictoCalor.bajaAlgo);
      expect(veredictoCalor(0.6), VeredictoCalor.bajaMucho);
    });

    test('estado térmico de Android y núcleos', () {
      expect(estadoTermico(0), EstadoTermico.normal);
      expect(estadoTermico(3), EstadoTermico.severo);
      expect(estadoTermico(null), EstadoTermico.desconocido);
      expect(estadoTermico(9), EstadoTermico.desconocido);
      expect(const Nucleo(actualMhz: 1000, maxMhz: 2000).uso, 0.5);
      expect(const Nucleo().uso, isNull);
    });

    test('reinicio recomendado después de una semana', () {
      expect(convieneReiniciar(const Duration(days: 8)), isTrue);
      expect(convieneReiniciar(const Duration(days: 2)), isFalse);
      expect(fmtEncendido(const Duration(days: 1, hours: 3)), '1 día');
      expect(fmtEncendido(const Duration(hours: 5)), '5 h');
      expect(modoCompilacion(maximo: true), 'speed');
      expect(modoCompilacion(maximo: false), 'speed-profile');
    });
  });
}
