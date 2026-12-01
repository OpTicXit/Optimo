import 'dart:async';
import 'dart:isolate';

import 'package:flutter/services.dart';

import '../domain/entidades.dart';
import '../domain/logica/analizador.dart';
import '../domain/logica/duplicados.dart';
import '../domain/servicios.dart';
import 'canales.dart';

/// Ejecuta [analizarDuplicados] en un isolate aparte para no congelar la interfaz.
/// El isolate habla con Kotlin mediante BackgroundIsolateBinaryMessenger; el canal
/// "optimo/medios" atiende en una cola en segundo plano.
class EjecutorAnalisisIsolate implements EjecutorAnalisis {
  @override
  Stream<Object> analizar(List<ArchivoMedio> imagenes, {int umbral = 6}) {
    final porUri = {for (final a in imagenes) a.uri: a};
    late final StreamController<Object> salida;
    Isolate? iso;
    final recepcion = ReceivePort();

    Future<void> iniciar() async {
      iso = await Isolate.spawn(
        _entrada,
        [recepcion.sendPort, RootIsolateToken.instance!, [for (final a in imagenes) a.toMap()], umbral],
        errorsAreFatal: true,
      );
      await for (final m in recepcion) {
        final l = m as List<Object?>;
        switch (l[0]) {
          case 'p':
            salida.add(ProgresoAnalisis(FaseAnalisis.values[l[1]! as int], l[2]! as int, l[3]! as int));
          case 'r':
            List<GrupoDuplicados> grupos(Object? g, bool exacto) => [
                  for (final x in g! as List<Object?>)
                    () {
                      final uris = (x! as List<Object?>).cast<String>();
                      final archivos = [for (final u in uris) porUri[u]!];
                      return GrupoDuplicados(archivos: archivos, exacto: exacto, conservar: archivos.first);
                    }(),
                ];
            salida.add(ResultadoDuplicados(
              exactos: grupos(l[1], true),
              parecidas: grupos(l[2], false),
              analizadas: l[3]! as int,
            ));
            await salida.close();
          case 'e':
            salida.addError(Exception(l[1]));
            await salida.close();
        }
        if (salida.isClosed) break;
      }
      recepcion.close();
    }

    salida = StreamController<Object>(
      onListen: iniciar,
      onCancel: () {
        iso?.kill(priority: Isolate.immediate);
        recepcion.close();
      },
    );
    return salida.stream;
  }
}

Future<void> _entrada(List<Object?> args) async {
  final envio = args[0]! as SendPort;
  try {
    BackgroundIsolateBinaryMessenger.ensureInitialized(args[1]! as RootIsolateToken);
    final imagenes = [
      for (final m in args[2]! as List<Object?>) ArchivoMedio.fromMap(m! as Map<Object?, Object?>),
    ];
    var ultimo = DateTime.fromMillisecondsSinceEpoch(0);
    final r = await analizarDuplicados(
      imagenes,
      FuenteAnalisisCanal(),
      umbral: args[3]! as int,
      progreso: (p) {
        // como máximo ~20 mensajes por segundo para no saturar la interfaz
        final ahora = DateTime.now();
        if (p.fase == FaseAnalisis.listo || p.hechos == p.total || ahora.difference(ultimo).inMilliseconds > 50) {
          ultimo = ahora;
          envio.send(['p', p.fase.index, p.hechos, p.total]);
        }
      },
    );
    List<List<String>> uris(List<GrupoDuplicados> g) => [
          for (final x in g) [for (final a in x.archivos) a.uri],
        ];
    envio.send(['r', uris(r.exactos), uris(r.parecidas), r.analizadas]);
  } catch (e) {
    envio.send(['e', '$e']);
  }
}
