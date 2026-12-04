import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/bateria_salud.dart';
import 'package:optimo/domain/logica/desarrollador.dart';
import 'package:optimo/domain/logica/pantalla.dart';
import 'package:optimo/domain/logica/perfiles.dart';

Bateria _b({int nivel = 60, double temp = 30, SaludBateria salud = SaludBateria.buena, EstadoCarga estado = EstadoCarga.descargando}) =>
    Bateria(nivel: nivel, temperaturaC: temp, salud: salud, estado: estado, conectado: null);

void main() {
  group('guía de opciones de desarrollador', () {
    test('cada opción tiene id único y textos completos', () {
      final ids = opcionesDesarrollador.map((o) => o.id).toSet();
      expect(ids.length, opcionesDesarrollador.length);
      for (final o in opcionesDesarrollador) {
        expect(o.nombre, isNotEmpty);
        expect(o.queHace, isNotEmpty);
        expect(o.recomendacion, isNotEmpty);
      }
      for (final c in CategoriaDev.values) {
        expect(opcionesDesarrollador.where((o) => o.categoria == c), isNotEmpty, reason: '$c sin opciones');
      }
    });

    test('las que no conviene tocar explican qué se pierde', () {
      for (final o in opcionesDesarrollador.where((o) => o.veredicto == Veredicto.noTocar)) {
        expect(o.costo, isNotNull, reason: o.id);
      }
    });

    test('los interruptores usan claves que Optimo puede restaurar y que Kotlin permite', () {
      final kotlin = File('android/app/src/main/kotlin/com/opticxit/optimo/ShizukuHandler.kt').readAsStringSync();
      for (final c in clavesRestaurables) {
        expect(kotlin, contains('"$c"'), reason: '$c no está en la lista cerrada de Kotlin');
      }
      for (final o in opcionesDesarrollador.where((o) => o.tipo == TipoControl.interruptor)) {
        expect(clavesRestaurables, contains(o.clave), reason: o.id);
      }
    });

    test('estado del interruptor: sin valor usa el comportamiento de Android', () {
      final wifi = opcionesDesarrollador.firstWhere((o) => o.id == 'limitarWifi');
      expect(wifi.encendido(const {}), isTrue);
      expect(wifi.encendido(const {ClaveDev.limitarBusquedaWifi: '0'}), isFalse);
      final toques = opcionesDesarrollador.firstWhere((o) => o.id == 'mostrarToques');
      expect(toques.encendido(const {}), isFalse);
      expect(toques.cambio(true), const CambioAjuste(ClaveDev.mostrarToques, '1'));
    });

    test('la aceleración de tethering usa la clave invertida', () {
      final o = opcionesDesarrollador.firstWhere((o) => o.id == 'tethering');
      expect(o.encendido(const {ClaveDev.sinAceleracionTethering: '0'}), isTrue);
      expect(o.encendido(const {ClaveDev.sinAceleracionTethering: '1'}), isFalse);
      expect(o.cambio(false), const CambioAjuste(ClaveDev.sinAceleracionTethering, '1'));
    });

    test('restaurar también devuelve los ajustes nuevos', () {
      final r = cambiosRestaurar(const {ClaveDev.mostrarToques: '0', ClaveDev.retrasoPresionar: null});
      expect(r, const [CambioAjuste(ClaveDev.mostrarToques, '0'), CambioAjuste(ClaveDev.retrasoPresionar, null)]);
    });
  });

  group('salud de la batería', () {
    test('normaliza las unidades que informa cada fabricante', () {
      expect(normalizarCorriente(-1450000), 1450);
      expect(normalizarCorriente(850), 850); // ya en mA
      expect(normalizarCorriente(0), isNull);
      expect(normalizarCarga(3200000), 3200);
      expect(normalizarCarga(3200), 3200);
      expect(normalizarCarga(-1), isNull);
    });

    test('estima la capacidad y el desgaste solo cuando es creíble', () {
      expect(estimarCapacidad(3200, 76), 4211);
      expect(estimarCapacidad(300, 10), isNull); // nivel muy bajo
      expect(calcularDesgaste(4211, 4575), closeTo(0.0796, 0.001));
      expect(calcularDesgaste(6000, 4575), isNull); // contador inflado
      expect(calcularDesgaste(1000, 4575), isNull); // contador roto
      expect(calcularDesgaste(4000, null), isNull);
    });

    test('avisa del calor primero y no inventa problemas', () {
      expect(consejosBateria(DetalleBateria(bateria: _b())), isEmpty);
      final caliente = consejosBateria(DetalleBateria(bateria: _b(temp: 44)));
      expect(caliente.first.nivel, NivelAviso.alerta);
      expect(caliente.first.titulo, contains('caliente'));
      final fallo = consejosBateria(DetalleBateria(bateria: _b(salud: SaludBateria.sobrevoltaje)));
      expect(fallo.single.nivel, NivelAviso.alerta);
    });

    test('al cargar casi lleno recomienda la protección de carga', () {
      final c = consejosBateria(DetalleBateria(bateria: _b(nivel: 95, estado: EstadoCarga.cargando)));
      expect(c.single.texto, contains('80 %'));
    });

    test('desgaste alto genera aviso con el porcentaje', () {
      final c = consejosBateria(DetalleBateria(bateria: _b(nivel: 80), capacidadDisenoMah: 5000, cargaActualMah: 2800));
      expect(c.single.titulo, contains('30 %'));
    });

    test('los hábitos desmienten la "calibración"', () {
      expect(habitosBateria.any((h) => h.$1.contains('calibrar')), isTrue);
    });
  });

  group('pruebas de pantalla', () {
    test('la cuadrícula se adapta al tamaño', () {
      final r = CuadriculaTactil.para(400, 860);
      expect(r.columnas, 8);
      expect(r.filas, 17);
      expect(CuadriculaTactil.para(100, 100).columnas, 4); // mínimo
    });

    test('marcar celdas y detectar las que faltan', () {
      final r = CuadriculaTactil(4, 4);
      expect(r.celda(0, 0, 400, 400), 0);
      expect(r.celda(399, 399, 400, 400), 15);
      expect(r.celda(-1, 5, 400, 400), isNull);
      expect(r.marcar(150, 50, 400, 400), isTrue);
      expect(r.marcar(160, 60, 400, 400), isFalse); // misma celda
      expect(r.faltantes.length, 15);
    });

    test('un deslizamiento rápido marca todas las celdas del camino', () {
      final r = CuadriculaTactil(4, 4);
      r.marcarTrazo(10, 10, 390, 10, 400, 400);
      expect(r.tocadas, {0, 1, 2, 3});
      for (var y = 50.0; y < 400; y += 100) {
        r.marcarTrazo(0, y, 399, y, 400, 400);
      }
      expect(r.completa, isTrue);
      expect(r.cobertura, 1);
      r.reiniciar();
      expect(r.tocadas, isEmpty);
    });

    test('mide la frecuencia con la mediana e ignora saltos', () {
      final intervalos = [
        for (var i = 0; i < 40; i++) const Duration(microseconds: 8333),
        const Duration(milliseconds: 50), // un cuadro perdido
      ];
      expect(hzRedondeados(hzMedidos(intervalos)!), 120);
      expect(hzMedidos(const [Duration(milliseconds: 16)]), isNull); // pocas muestras
      expect(hzRedondeados(59.94), 60);
      expect(hzRedondeados(87), 87);
    });

    test('calcula la diagonal en pulgadas', () {
      expect(pulgadas(1080, 2400, 428.6, 427.2), closeTo(6.16, 0.01));
      expect(pulgadas(0, 2400, 400, 400), isNull);
    });

    test('la guía del toque no promete recalibrar la pantalla', () {
      expect(arreglosToque.last.$2, contains('Ninguna app puede recalibrarlo'));
    });
  });
}
