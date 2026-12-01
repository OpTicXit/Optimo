import 'package:flutter_test/flutter_test.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/revision.dart';

const gb = 1024 * 1024 * 1024, mb = 1024 * 1024;
final ahora = DateTime(2026, 12, 1);

EstadoSistema sistema({
  List<double> anim = const [1, 1, 1],
  bool ahorro = false,
  int termico = 0,
  bool fondo = false,
  DateTime? parche,
  Duration encendido = const Duration(days: 1),
  bool escribir = false,
}) =>
    EstadoSistema(
      animaciones: anim,
      ahorroBateria: ahorro,
      termico: termico,
      fondoAnimado: fondo,
      parcheSeguridad: parche ?? DateTime(2026, 11, 1),
      encendido: encendido,
      desarrollador: false,
      puedeEscribir: escribir,
    );

Bateria bateria(double t) => Bateria(
    nivel: 80, temperaturaC: t, salud: SaludBateria.buena, estado: EstadoCarga.descargando, conectado: null);

ResultadoRevision r({
  int libre = 60,
  EstadoSistema? s,
  double temp = 30,
  List<UsoApp>? apps = const [],
}) =>
    revisar(
      almacenamiento: Almacenamiento(total: 128 * gb, libre: libre * gb),
      bateria: bateria(temp),
      sistema: s ?? sistema(anim: const [0.5, 0.5, 0.5]),
      apps30Dias: apps,
      ahora: ahora,
      paquetePropio: 'com.opticxit.optimo',
    );

Hallazgo h(ResultadoRevision x, String id) => x.hallazgos.firstWhere((e) => e.id == id);

void main() {
  test('un teléfono en orden saca 100 y no tiene pendientes', () {
    final x = r();
    expect(x.puntuacion, 100);
    expect(x.pendientes, isEmpty);
  });

  test('espacio: menos del 10 % es importante, menos del 15 % es sugerencia', () {
    expect(h(r(libre: 10), 'espacio').gravedad, Gravedad.importante); // 7,8 %
    expect(h(r(libre: 16), 'espacio').gravedad, Gravedad.sugerencia); // 12,5 %
    expect(h(r(libre: 30), 'espacio').gravedad, Gravedad.bien);
    expect(r(libre: 10).puntuacion, 75);
  });

  test('temperatura por estado térmico o por grados', () {
    expect(h(r(s: sistema(anim: const [0.5], termico: 2)), 'temperatura').gravedad, Gravedad.importante);
    expect(h(r(temp: 43), 'temperatura').gravedad, Gravedad.importante);
    expect(h(r(temp: 39), 'temperatura').gravedad, Gravedad.sugerencia);
  });

  test('animaciones a 1x sugieren 0,5x y explican el modo ADB', () {
    final sinAdb = h(r(s: sistema()), 'animaciones');
    expect(sinAdb.gravedad, Gravedad.sugerencia);
    expect(sinAdb.accion, AccionRevision.animaciones);
    expect(sinAdb.detalle, contains('modo avanzado'));
    final conAdb = h(r(s: sistema(escribir: true)), 'animaciones');
    expect(conAdb.detalle, contains('volver a 1x'));
    expect(h(r(s: sistema(anim: const [0, 0, 0])), 'animaciones').titulo, 'Animaciones desactivadas');
  });

  test('ahorro de batería, fondo animado y reinicio', () {
    final x = r(s: sistema(anim: const [0.5], ahorro: true, fondo: true, encendido: const Duration(days: 9)));
    expect(x.pendientes.map((e) => e.id), containsAll(['ahorro', 'fondo', 'reinicio']));
    expect(x.puntuacion, 85);
  });

  test('parche de seguridad viejo', () {
    expect(h(r(s: sistema(anim: const [0.5], parche: DateTime(2025, 1, 1))), 'parche').gravedad, Gravedad.importante);
    expect(h(r(s: sistema(anim: const [0.5], parche: DateTime(2026, 3, 1))), 'parche').gravedad, Gravedad.sugerencia);
  });

  test('apps sin usar: excluye las del sistema y la propia', () {
    final apps = [
      UsoApp(paquete: 'a', nombre: 'Juego viejo', tiempoPrimerPlanoMs: 0, bytesApp: 900 * mb, ultimoUso: DateTime(2026, 8, 1)),
      const UsoApp(paquete: 'b', nombre: 'Teléfono', tiempoPrimerPlanoMs: 0, sistema: true),
      const UsoApp(paquete: 'com.opticxit.optimo', nombre: 'Optimo', tiempoPrimerPlanoMs: 0),
      const UsoApp(paquete: 'c', nombre: 'Chat', tiempoPrimerPlanoMs: 5000),
      const UsoApp(paquete: 'd', nombre: 'Fotos', tiempoPrimerPlanoMs: 1000, bytesApp: 10 * mb, bytesCache: 600 * mb),
    ];
    final x = r(apps: apps);
    final sinUso = h(x, 'sinUso');
    expect(sinUso.apps.map((a) => a.nombre), ['Juego viejo']);
    expect(sinUso.detalle, contains('900 MB'));
    expect(h(x, 'caches').apps.single.nombre, 'Fotos');
  });

  test('sin acceso a datos de uso sugiere activarlo sin restar puntos', () {
    final x = r(apps: null);
    expect(h(x, 'apps').accion, AccionRevision.accesoUso);
    expect(x.puntuacion, 100);
  });

  test('la puntuación nunca baja de 0 y los importantes van primero', () {
    final x = r(
      libre: 5,
      temp: 45,
      s: sistema(ahorro: true, fondo: true, parche: DateTime(2024), encendido: const Duration(days: 30)),
    );
    expect(x.puntuacion, inInclusiveRange(0, 100));
    expect(x.pendientes.first.gravedad, Gravedad.importante);
  });

  test('ningún texto promete velocidad que no se pueda medir', () {
    final x = r(libre: 5, temp: 45, s: sistema(ahorro: true, fondo: true, parche: DateTime(2024)), apps: null);
    final todo = x.hallazgos.map((e) => '${e.titulo} ${e.detalle}'.toLowerCase()).join(' ');
    for (final p in ['boost', 'acelera', 'virus', 'turbo', '%  más rápido']) {
      expect(todo.contains(p), isFalse, reason: p);
    }
  });
}
