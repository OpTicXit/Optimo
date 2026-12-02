import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:optimo/core/formato.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/analizador.dart';
import 'package:optimo/domain/logica/dhash.dart';
import 'package:optimo/domain/logica/duplicados.dart';
import 'package:optimo/domain/logica/mantenimiento.dart';
import 'package:optimo/domain/logica/meses.dart';
import 'package:optimo/domain/logica/novedades.dart';
import 'package:optimo/domain/logica/release_github.dart';
import 'package:optimo/domain/logica/perfiles.dart';
import 'package:optimo/domain/servicios.dart';

const gb = 1024 * 1024 * 1024, mb = 1024 * 1024;

ArchivoMedio foto(int id, {int tamano = 1000, DateTime? fecha, int ancho = 100, int alto = 100}) => ArchivoMedio(
      id: id,
      uri: 'content://media/external/images/media/$id',
      nombre: 'IMG_$id.jpg',
      tamano: tamano,
      fecha: fecha ?? DateTime(2026, 1, id),
      tipo: TipoMedio.imagen,
      ancho: ancho,
      alto: alto,
    );

/// Imagen 9x8 en degradado horizontal (decreciente) con ruido opcional.
List<int> degradado({int semilla = 0, int ruido = 0, bool invertido = false}) {
  final r = Random(semilla);
  return [
    for (var y = 0; y < 8; y++)
      for (var x = 0; x < 9; x++)
        ((invertido ? x * 28 : 255 - x * 28) + (ruido == 0 ? 0 : r.nextInt(ruido))).clamp(0, 255),
  ];
}

class FuenteFalsa implements FuenteAnalisis {
  FuenteFalsa(this.huellas, this.pixeles);
  final Map<String, String> huellas;
  final Map<String, List<int>> pixeles;
  final llamadasHuella = <String>[];
  @override
  Future<String?> huella(String uri) async {
    llamadasHuella.add(uri);
    return huellas[uri];
  }

  @override
  Future<List<int>?> grises(String uri, int ancho, int alto) async => pixeles[uri];
}

void main() {
  group('formato', () {
    test('bytes en español', () {
      expect(fmtBytes(0), '0 B');
      expect(fmtBytes(1536), '1,5 KB');
      expect(fmtBytes(5 * 1024 * 1024 * 1024), '5,0 GB');
      expect(fmtBytes(250 * 1024 * 1024), '250 MB');
    });
    test('duraciones', () {
      expect(fmtDuracion(30 * 1000), 'menos de 1 min');
      expect(fmtDuracion(45 * 60000), '45 min');
      expect(fmtDuracion(135 * 60000), '2 h 15 min');
      expect(fmtDuracion(120 * 60000), '2 h');
    });
    test('meses', () => expect(fmtMes(2026, 11), 'noviembre de 2026'));
  });

  group('dHash', () {
    test('un degradado decreciente da todos los bits en 1', () {
      final h = dHash(degradado());
      expect(h.hex, 'ffffffffffffffff');
      expect(dHash(degradado(invertido: true)).hex, '0000000000000000');
      expect(h.distancia(dHash(degradado(invertido: true))), 64);
    });
    test('ruido leve casi no cambia el hash', () {
      final a = dHash(degradado());
      final b = dHash(degradado(semilla: 3, ruido: 10));
      expect(a.distancia(b), lessThanOrEqualTo(6));
    });
    test('rechaza tamaños incorrectos', () {
      expect(() => dHash(List.filled(64, 0)), throwsArgumentError);
    });
  });

  group('agrupación', () {
    test('exactos: mismo tamaño y huella; conserva el más antiguo', () {
      final a = foto(1, fecha: DateTime(2025)), b = foto(2), c = foto(3), d = foto(4, tamano: 2000);
      final g = agruparExactos({a: 'x', b: 'x', c: 'y', d: 'x'});
      expect(g.length, 1);
      expect(g.single.conservar, a);
      expect(g.single.archivos.toSet(), {a, b});
      expect(g.single.bytesRecuperables, 1000);
    });

    test('parecidas: unión transitiva y conserva la de mayor resolución', () {
      final base = Huella64(0xFFFFFFFF, 0xFFFFFFFF);
      final a = foto(1), b = foto(2, ancho: 4000, alto: 3000), c = foto(3), lejos = foto(4);
      final g = agruparParecidas({
        a: base,
        b: Huella64(0xFFFFFFF0, 0xFFFFFFFF), // a 4 bits de a
        c: Huella64(0xFFFFFF00, 0xFFFFFFFF), // a 8 de a, a 4 de b
        lejos: const Huella64(0, 0),
      }, umbral: 5);
      expect(g.length, 1);
      expect(g.single.archivos.toSet(), {a, b, c});
      expect(g.single.conservar, b);
      expect(g.single.archivos.first, b);
    });

    test('árbol BK coincide con la búsqueda por fuerza bruta', () {
      final r = Random(42);
      final hs = <ArchivoMedio, Huella64>{
        for (var i = 0; i < 300; i++)
          foto(i): Huella64(r.nextInt(1 << 32) & (i.isEven ? 0xFFFF0000 : 0xFFFFFFFF), r.nextInt(1 << 16)),
      };
      final grupos = agruparParecidas(hs, umbral: 8);
      // fuerza bruta con unión
      final l = hs.entries.toList();
      final padre = List.generate(l.length, (i) => i);
      int raiz(int i) => padre[i] == i ? i : padre[i] = raiz(padre[i]);
      for (var i = 0; i < l.length; i++) {
        for (var j = 0; j < i; j++) {
          if (l[i].value.distancia(l[j].value) <= 8) padre[raiz(i)] = raiz(j);
        }
      }
      final esperado = <int, Set<ArchivoMedio>>{};
      for (var i = 0; i < l.length; i++) {
        esperado.putIfAbsent(raiz(i), () => {}).add(l[i].key);
      }
      final esperadoGrupos = esperado.values.where((s) => s.length > 1).map((s) => s.toSet()).toSet();
      expect(grupos.map((g) => g.archivos.toSet()).toSet(), esperadoGrupos);
    });
  });

  group('analizador', () {
    test('solo calcula huellas de fotos con tamaño repetido y no repite copias en parecidas', () async {
      final a = foto(1, tamano: 500, fecha: DateTime(2024)), b = foto(2, tamano: 500), c = foto(3, tamano: 700);
      final d = foto(4, tamano: 900);
      final fuente = FuenteFalsa(
        {a.uri: 'h1', b.uri: 'h1'},
        {
          a.uri: degradado(),
          b.uri: degradado(),
          c.uri: degradado(semilla: 1, ruido: 8), // parecida a "a"
          d.uri: degradado(invertido: true),
        },
      );
      final progresos = <ProgresoAnalisis>[];
      final r = await analizarDuplicados([a, b, c, d], fuente, progreso: progresos.add);
      expect(fuente.llamadasHuella.toSet(), {a.uri, b.uri});
      expect(r.exactos.single.archivos.toSet(), {a, b});
      expect(r.exactos.single.conservar, a);
      expect(r.parecidas.single.archivos.toSet(), {a, c}); // b no aparece: es copia exacta de a
      expect(progresos.last.fase, FaseAnalisis.listo);
      final fases = progresos.map((p) => p.fase.index).toList();
      expect(fases, orderedEquals([...fases]..sort()));
    });

    test('se puede cancelar', () async {
      final fotos = [for (var i = 0; i < 50; i++) foto(i, tamano: 100)];
      var n = 0;
      final r = await analizarDuplicados(
        fotos,
        FuenteFalsa({}, {}),
        progreso: (_) => n++,
        cancelado: () => n >= 5,
      );
      expect(r.exactos, isEmpty);
      expect(n, lessThan(10));
    });
  });

  group('meses', () {
    test('agrupa del más reciente al más antiguo', () {
      final g = agruparPorMes([
        foto(1, fecha: DateTime(2026, 3, 2)),
        foto(2, fecha: DateTime(2026, 11, 5)),
        foto(3, fecha: DateTime(2026, 3, 20)),
      ]);
      expect([for (final x in g) '${x.anio}-${x.mes}'], ['2026-11', '2026-3']);
      expect(g.last.archivos.first.id, 3);
      expect(g.last.bytes, 2000);
    });
    test('hace N meses respeta el fin de mes', () {
      expect(haceMeses(DateTime(2026, 3, 31), 1), DateTime(2026, 2, 28));
      expect(haceMeses(DateTime(2026, 1, 15), 6), DateTime(2025, 7, 15));
    });
  });

  group('novedades', () {
    const todas = [
      Novedad(version: '1.2.0', fecha: '', cambios: ['c']),
      Novedad(version: '1.1.0', fecha: '', cambios: ['b']),
      Novedad(version: '1.0.0', fecha: '', cambios: ['a']),
    ];
    test('compara versiones', () {
      expect(compararVersiones('1.10.0', '1.9.3'), greaterThan(0));
      expect(compararVersiones('1.0.0+5', '1.0.0'), 0);
    });
    test('primera instalación y misma versión no muestran nada', () {
      expect(novedadesParaMostrar(todas, ultimaVista: null, actual: '1.2.0+9'), isEmpty);
      expect(novedadesParaMostrar(todas, ultimaVista: '1.2.0+9', actual: '1.2.0+9'), isEmpty);
    });
    test('saltar versiones muestra todas las intermedias, la más nueva primero', () {
      expect(novedadesParaMostrar(todas, ultimaVista: '1.0.0+1', actual: '1.2.0+3').map((n) => n.version), ['1.2.0', '1.1.0']);
    });
    test('otra compilación de la misma versión (APK de prueba) muestra la versión actual', () {
      expect(novedadesParaMostrar(todas, ultimaVista: '1.1.0+4', actual: '1.1.0+7').single.version, '1.1.0');
    });
  });

  group('plan de mantenimiento', () {
    const listo = EstadoShizuku(instalado: true, activo: true, permitido: true);
    const sin = EstadoShizuku(instalado: false, activo: false, permitido: false);
    Bateria bat(int n, {bool carga = false}) => Bateria(
        nivel: n, temperaturaC: 30, salud: SaludBateria.buena,
        estado: carga ? EstadoCarga.cargando : EstadoCarga.descargando, conectado: null);
    PasoPlan p(List<PasoPlan> l, PasoMantenimiento x) => l.firstWhere((e) => e.paso == x);

    test('con Shizuku recomienda caché, animaciones y optimizar; nunca cerrar apps', () {
      final l = planMantenimiento(cacheTotal: 600 * mb, escalaAnimacion: 1, puedeEscribirAjustes: false, shizuku: listo, bateria: bat(80));
      expect(p(l, PasoMantenimiento.borrarCaches).recomendado, isTrue);
      expect(p(l, PasoMantenimiento.animaciones).recomendado, isTrue);
      expect(p(l, PasoMantenimiento.optimizarApps).recomendado, isTrue);
      expect(p(l, PasoMantenimiento.cerrarSegundoPlano).recomendado, isFalse);
      expect(p(l, PasoMantenimiento.cerrarSegundoPlano).disponible, isTrue);
    });
    test('sin Shizuku solo queda animaciones si hay modo ADB', () {
      final l = planMantenimiento(cacheTotal: gb, escalaAnimacion: 1, puedeEscribirAjustes: true, shizuku: sin, bateria: null);
      expect(l.where((e) => e.disponible).map((e) => e.paso), [PasoMantenimiento.animaciones]);
      expect(p(l, PasoMantenimiento.borrarCaches).motivoNoDisponible, contains('Shizuku'));
    });
    test('con poca batería no recomienda optimizar, salvo que esté cargando', () {
      expect(p(planMantenimiento(cacheTotal: 0, escalaAnimacion: .5, puedeEscribirAjustes: false, shizuku: listo, bateria: bat(15)),
          PasoMantenimiento.optimizarApps).recomendado, isFalse);
      expect(p(planMantenimiento(cacheTotal: 0, escalaAnimacion: .5, puedeEscribirAjustes: false, shizuku: listo, bateria: bat(15, carga: true)),
          PasoMantenimiento.optimizarApps).recomendado, isTrue);
    });
    test('caché pequeña y animaciones ya rápidas no se recomiendan', () {
      final l = planMantenimiento(cacheTotal: 20 * mb, escalaAnimacion: .5, puedeEscribirAjustes: true, shizuku: listo, bateria: bat(90));
      expect(p(l, PasoMantenimiento.borrarCaches).recomendado, isFalse);
      expect(p(l, PasoMantenimiento.animaciones).recomendado, isFalse);
    });
    test('el informe solo cuenta mejoras', () {
      const i = Informe(
        Fotografia(libre: 10 * gb, cache: gb, ramDisponible: 2 * gb, puntuacion: 70),
        Fotografia(libre: 11 * gb, cache: 0, ramDisponible: gb, puntuacion: 85),
      );
      expect(i.espacioLiberado, gb);
      expect(i.cacheLiberada, gb);
      expect(i.ramLiberada, 0);
      expect(i.cambioPuntuacion, 15);
    });
  });

  group('release de GitHub', () {
    Map<String, Object?> release({String tag = 'v1.3.0', bool pre = false, List<String> archivos = const ['optimo-1.3.0-github.apk', 'optimo-1.3.0-play.aab']}) => {
          'tag_name': tag,
          'prerelease': pre,
          'draft': false,
          'body': 'Novedades',
          'assets': [
            for (final n in archivos) {'name': n, 'browser_download_url': 'https://github.com/x/$n', 'size': 1000},
          ],
        };
    test('encuentra el APK de la variante github', () {
      final r = leerRelease(release())!;
      expect(r.version, '1.3.0');
      expect(r.urlApk, endsWith('optimo-1.3.0-github.apk'));
      expect(r.notas, 'Novedades');
      expect(hayVersionNueva(r, '1.2.1'), isTrue);
      expect(hayVersionNueva(r, '1.3.0'), isFalse);
    });
    test('ignora pre-releases, tags raros y versiones sin APK de github', () {
      expect(leerRelease(release(pre: true)), isNull);
      expect(leerRelease(release(tag: 'prueba-4')), isNull);
      expect(leerRelease(release(archivos: ['optimo-1.3.0-play.apk'])), isNull);
    });
  });

  group('perfiles del sistema', () {
    const orig = {ClaveSistema.datosSiempre: '1', ClaveSistema.refrescoMin: null, ClaveSistema.ahorro: '0'};
    Map<String, String?> mapa(List<CambioAjuste> l) => {for (final c in l) c.clave: c.valor};

    test('juegos fija el refresco al máximo, sin ahorro y datos listos', () {
      final m = mapa(cambiosDePerfil(Perfil.juegos, refrescoMaxHz: 120, originales: orig));
      expect(m[ClaveSistema.refrescoMax], '120');
      expect(m[ClaveSistema.refrescoMin], '120');
      expect(m[ClaveSistema.ahorro], '0');
      expect(m[ClaveSistema.datosSiempre], '1');
      expect(m[ClaveSistema.animador], '0.5');
    });
    test('en pantallas de 60 Hz no toca el refresco', () {
      final m = mapa(cambiosDePerfil(Perfil.juegos, refrescoMaxHz: 60, originales: orig));
      expect(m.containsKey(ClaveSistema.refrescoMax), isFalse);
    });
    test('ahorro baja a 60 Hz y activa el ahorro de Android', () {
      final m = mapa(cambiosDePerfil(Perfil.ahorro, refrescoMaxHz: 120, originales: orig));
      expect(m[ClaveSistema.refrescoMax], '60');
      expect(m[ClaveSistema.ahorro], '1');
      expect(m[ClaveSistema.datosSiempre], '0');
    });
    test('diario devuelve el mínimo y los datos a sus valores originales', () {
      final m = mapa(cambiosDePerfil(Perfil.diario, refrescoMaxHz: 120, originales: orig));
      expect(m[ClaveSistema.refrescoMin], isNull);
      expect(m.containsKey(ClaveSistema.refrescoMin), isTrue);
      expect(m[ClaveSistema.datosSiempre], '1');
    });
    test('DNS: cambiar y reconocer el proveedor', () {
      final m = mapa(cambiosDns(OpcionDns.cloudflare, const {}));
      expect(m[ClaveSistema.dnsModo], 'hostname');
      expect(m[ClaveSistema.dnsServidor], 'one.one.one.one');
      expect(dnsActual(m), OpcionDns.cloudflare);
      expect(dnsActual(const {ClaveSistema.dnsModo: 'off'}), OpcionDns.desactivado);
      expect(dnsActual(const {ClaveSistema.dnsModo: 'opportunistic'}), OpcionDns.original);
    });
    test('restaurar vuelve exactamente a lo guardado, incluidos los valores vacíos', () {
      final r = mapa(cambiosRestaurar(const {ClaveSistema.animador: '1.0', ClaveSistema.refrescoMin: null}));
      expect(r, {ClaveSistema.animador: '1.0', ClaveSistema.refrescoMin: null});
    });
    test('los textos de cada perfil dicen lo que cuesta', () {
      for (final p in Perfil.values) {
        expect(describirPerfil(p, refrescoMaxHz: 120).costo, isNotEmpty);
      }
    });
  });
}
