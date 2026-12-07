import 'package:flutter_test/flutter_test.dart';
import 'package:optimo/domain/entidades.dart';
import 'package:optimo/domain/logica/historial_bateria.dart';
import 'package:optimo/domain/logica/juego.dart';
import 'package:optimo/domain/logica/perfiles.dart';
import 'package:optimo/domain/logica/whatsapp.dart';

ArchivoMedio _a(String carpeta, int tamano, {DateTime? fecha}) => ArchivoMedio(
    id: carpeta.hashCode ^ tamano,
    uri: 'content://x/$tamano',
    nombre: 'f$tamano',
    tamano: tamano,
    fecha: fecha ?? DateTime(2026, 11, 1),
    tipo: TipoMedio.otro,
    carpeta: carpeta);

void main() {
  group('resolución', () {
    test('lee wm size y wm density sin cambios', () {
      final r = leerResolucionWm('Physical size: 1080x2400\n', 'Physical density: 420\n')!;
      expect((r.ancho, r.alto, r.densidad), (1080, 2400, 420));
      expect(r.tamanoParaRestaurar, 'reset');
      expect(r.densidadParaRestaurar, 'reset');
    });

    test('recuerda un cambio que ya había', () {
      final r = leerResolucionWm('Physical size: 1440x3200\nOverride size: 1080x2400', 'Physical density: 560\nOverride density: 420')!;
      expect(r.tamanoParaRestaurar, '1080x2400');
      expect(r.densidadParaRestaurar, '420');
    });

    test('salida rara → null', () {
      expect(leerResolucionWm('Error', ''), isNull);
    });

    test('reduce tamaño y densidad en la misma proporción, con medidas pares', () {
      const r = ResolucionPantalla(ancho: 1080, alto: 2400, densidad: 420);
      final (a, b, d) = resolucionReducida(r, 0.75);
      expect((a, b, d), (810, 1800, 315));
      final (a2, b2, _) = resolucionReducida(r, 0.67);
      expect(a2.isEven && b2.isEven, isTrue);
      expect(ahorroPixeles(0.75), closeTo(0.4375, 1e-9));
    });

    test('la lista cerrada de Kotlin acepta lo que la app pide', () {
      for (final f in factoresResolucion) {
        final (a, b, d) = resolucionReducida(const ResolucionPantalla(ancho: 720, alto: 1600, densidad: 280), f);
        expect(a, inInclusiveRange(320, 4000));
        expect(b, inInclusiveRange(320, 4000));
        expect(d, inInclusiveRange(120, 800));
      }
    });
  });

  group('sesión de juego', () {
    test('no molestar: zen_mode → modo de cmd', () {
      expect(modoNoMolestar('0'), 'off');
      expect(modoNoMolestar('1'), 'priority');
      expect(modoNoMolestar('2'), 'none');
      expect(modoNoMolestar('3'), 'alarms');
      expect(modoNoMolestar(null), 'off');
    });

    test('se guarda y se lee igual', () {
      final s = SesionJuego(
          paquete: 'com.juego',
          nombre: 'Juego',
          inicio: DateTime(2026, 12, 7, 20),
          ajustesAntes: {ClaveSistema.ahorro: '1', ClaveSistema.refrescoMin: null},
          noMolestarAntes: 'off',
          tamanoAntes: 'reset',
          densidadAntes: '420');
      final l = SesionJuego.fromJson(s.toJson());
      expect(l.paquete, 'com.juego');
      expect(l.inicio, s.inicio);
      expect(l.ajustesAntes, s.ajustesAntes);
      expect((l.noMolestarAntes, l.tamanoAntes, l.densidadAntes), ('off', 'reset', '420'));
      expect(l.modoJuegoAntes, isNull);
    });

    test('ajustes para jugar', () {
      expect(cambiosParaJugar(refrescoMaxHz: 120).map((c) => c.clave), [ClaveSistema.refrescoMax, ClaveSistema.refrescoMin, ClaveSistema.ahorro]);
      expect(cambiosParaJugar(refrescoMaxHz: 60).map((c) => c.clave), [ClaveSistema.ahorro]);
      expect(cambiosParaJugar(refrescoMaxHz: 90).first.valor, '90');
    });
  });

  group('whatsapp', () {
    const m = 'Android/media/com.whatsapp/WhatsApp/Media';
    test('categorías por carpeta', () {
      expect(categoriaWa('$m/WhatsApp Images/'), CategoriaWa.imagenes);
      expect(categoriaWa('$m/WhatsApp Images/Sent/'), CategoriaWa.imagenes);
      expect(categoriaWa('$m/WhatsApp Video/'), CategoriaWa.videos);
      expect(categoriaWa('$m/WhatsApp Voice Notes/202449/'), CategoriaWa.notasVoz);
      expect(categoriaWa('$m/WhatsApp Audio/'), CategoriaWa.audios);
      expect(categoriaWa('$m/WhatsApp Animated Gifs/'), CategoriaWa.gifs);
      expect(categoriaWa('$m/WhatsApp Stickers/'), CategoriaWa.stickers);
      expect(categoriaWa('$m/WhatsApp Documents/'), CategoriaWa.otros);
      expect(esEnviado('$m/WhatsApp Video/Sent/'), isTrue);
      expect(esEnviado('$m/WhatsApp Video/'), isFalse);
      expect(esBusiness('Android/media/com.whatsapp.w4b/WhatsApp Business/Media/'), isTrue);
    });

    test('resumen y filtros', () {
      final archivos = [
        _a('$m/WhatsApp Video/', 500, fecha: DateTime(2025, 1, 1)),
        _a('$m/WhatsApp Video/Sent/', 300),
        _a('$m/WhatsApp Images/', 100),
      ];
      final r = resumirWa(archivos);
      expect(r.first.categoria, CategoriaWa.videos);
      expect((r.first.cantidad, r.first.bytes, r.first.bytesEnviados), (2, 800, 300));
      expect(filtrarWa(archivos, CategoriaWa.videos).map((a) => a.tamano), [500, 300]);
      expect(filtrarWa(archivos, CategoriaWa.videos, soloEnviados: true).map((a) => a.tamano), [300]);
      expect(filtrarWa(archivos, CategoriaWa.videos, antesDe: DateTime(2026)).map((a) => a.tamano), [500]);
    });
  });

  group('historial de batería', () {
    final t0 = DateTime(2026, 12, 6, 8).millisecondsSinceEpoch;
    String linea(int min, int nivel, {int temp = 300, bool carga = false}) => '${t0 + min * 60000},$nivel,$temp,${carga ? 1 : 0}';

    test('lee el csv e ignora líneas dañadas', () {
      final m = leerHistorial('${linea(15, 90)}\nbasura\n${linea(0, 91)}\n1,200,300,0\n');
      expect(m.map((x) => x.nivel), [91, 90]);
      expect(m.first.temperaturaC, 30.0);
    });

    test('consumo por hora sin contar cargas ni huecos', () {
      final m = leerHistorial([
        linea(0, 100), linea(15, 98), linea(30, 96), linea(45, 94), linea(60, 92), // 8 % en 1 h
        linea(240, 80), // hueco de 3 h: no cuenta
        linea(255, 85, carga: true), linea(270, 90, carga: true),
      ].join('\n'));
      expect(consumoPorHora(m), closeTo(8, 1e-9));
      expect(vecesCargado(m), 1);
      expect(duracionCargaCompleta(8), 12.5);
    });

    test('menos de una hora → sin dato', () {
      expect(consumoPorHora(leerHistorial('${linea(0, 50)}\n${linea(15, 49)}')), isNull);
      expect(temperaturaMaxima(const []), isNull);
    });
  });
}
