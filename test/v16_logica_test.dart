import 'package:flutter_test/flutter_test.dart';
import 'package:optimo/domain/logica/bateria_salud.dart';
import 'package:optimo/domain/logica/pantalla.dart';

void main() {
  group('medición de batería', () {
    test('la mediana ignora lecturas vacías y pide un mínimo de muestras', () {
      expect(medianaCorriente([1000, null, 1200, 0, 1100, 5000, 900]), 1100);
      expect(medianaCorriente([1000, 1200, 1100, 900]), isNull);
      expect(medianaCorriente([10, 20, 30, 40, 50, 60]), 35);
    });

    test('velocidad de carga por corriente', () {
      expect(velocidadCarga(500), VelocidadCarga.lenta);
      expect(velocidadCarga(1450), VelocidadCarga.normal);
      expect(velocidadCarga(2500), VelocidadCarga.rapida);
    });

    test('horas restantes y para llenar', () {
      expect(horasRestantes(cargaMah: 3000, consumoMa: 300), 10);
      expect(horasRestantes(cargaMah: null, consumoMa: 300), isNull);
      expect(horasParaLlenar(capacidadMah: 4000, nivel: 50, cargaMa: 2000), 1);
      expect(horasParaLlenar(capacidadMah: 4000, nivel: 100, cargaMa: 2000), isNull);
    });

    test('formato de horas', () {
      expect(fmtHoras(0.7), '42 min');
      expect(fmtHoras(2), '2 h');
      expect(fmtHoras(2.25), '2 h 15 min');
    });

    test('el mantenimiento a fondo tiene una acción por paso y recalibrar es solo del indicador', () {
      expect(pasosBateria.map((p) => p.accion).toSet().length, pasosBateria.length);
      expect(pasosRecalibrar, hasLength(3));
      expect(habitosBateria.any((h) => h.$2.contains('no pueden hacerlo')), isTrue);
    });
  });

  group('precisión del toque', () {
    final objetivos = [for (final (x, y) in objetivosPrecision) (x * 400, y * 800)];

    test('toques exactos: precisa y sin desvío', () {
      final r = evaluarPrecision(objetivos, objetivos, puntosPorMm: 6.3);
      expect(r.promedioMm, 0);
      expect(r.veredicto, Precision.precisa);
      expect(r.corrida, isFalse);
    });

    test('todos los toques corridos 4 mm hacia abajo: desviada y corrida', () {
      final toques = [for (final (x, y) in objetivos) (x, y + 4 * 6.3)];
      final r = evaluarPrecision(objetivos, toques, puntosPorMm: 6.3);
      expect(r.promedioMm, closeTo(4, 0.001));
      expect(r.corrida, isTrue);
      expect(r.veredicto, Precision.desviada);
    });

    test('un solo toque lejos marca la peor zona', () {
      final toques = [...objetivos];
      toques[8] = (toques[8].$1 - 5 * 6.3, toques[8].$2);
      final r = evaluarPrecision(objetivos, toques, puntosPorMm: 6.3);
      expect(nombresZona[r.peorZona], 'abajo a la derecha');
      expect(r.veredicto, Precision.aceptable);
    });

    test('puntos por mm: usa los dpi reales solo si son creíbles', () {
      expect(puntosPorMm(xdpi: 403.4, pixelesPorPunto: 2.625), closeTo(6.05, 0.01));
      expect(puntosPorMm(xdpi: 50, pixelesPorPunto: 2), closeTo(160 / 25.4, 0.001));
      expect(puntosPorMm(xdpi: 700, pixelesPorPunto: 1), closeTo(160 / 25.4, 0.001));
    });
  });

  test('arreglos de pantalla: colores del reparador y consejos de quemado', () {
    expect(coloresReparador, contains(0xFF000000));
    expect(consejosQuemado.first.$1, 'Usa el tema oscuro');
    expect(calibracionPantalla, isNotEmpty);
  });
}
