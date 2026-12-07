import 'package:flutter/services.dart';

import '../domain/entidades.dart';
import '../domain/logica/bateria_salud.dart';
import '../domain/logica/pantalla.dart';
import '../domain/servicios.dart';

const canalDispositivo = MethodChannel('optimo/dispositivo');
const canalMedios = MethodChannel('optimo/medios');
const canalApps = MethodChannel('optimo/apps');
const canalAcciones = MethodChannel('optimo/acciones');

int _i(Object? v) => (v as num?)?.toInt() ?? 0;

class ServicioDispositivoCanal implements ServicioDispositivo {
  @override
  Future<Almacenamiento> almacenamiento() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('almacenamiento') ?? {};
    return Almacenamiento(total: _i(m['total']), libre: _i(m['libre']));
  }

  @override
  Future<Memoria> memoria() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('memoria') ?? {};
    return Memoria(total: _i(m['total']), disponible: _i(m['disponible']), baja: m['baja'] == true);
  }

  @override
  Future<Bateria> bateria() async => _bateria(await canalDispositivo.invokeMapMethod<String, Object?>('bateria') ?? {});

  @override
  Future<DetalleBateria> bateriaDetalle() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('bateriaDetalle') ?? {};
    return DetalleBateria(
      bateria: _bateria(m),
      capacidadDisenoMah: (m['disenoMah'] as num?)?.toInt(),
      cargaActualMah: normalizarCarga((m['cargaUah'] as num?)?.toInt()),
      corrienteMa: normalizarCorriente((m['corrienteUa'] as num?)?.toInt()),
    );
  }

  @override
  Future<InfoPantalla> pantalla() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('pantalla') ?? {};
    double d(Object? v) => (v as num?)?.toDouble() ?? 0;
    return InfoPantalla(
      anchoPx: _i(m['anchoPx']),
      altoPx: _i(m['altoPx']),
      xdpi: d(m['xdpi']),
      ydpi: d(m['ydpi']),
      densidadDpi: _i(m['densidadDpi']),
      refrescoHz: d(m['refrescoHz']),
      frecuencias: [for (final f in (m['frecuencias'] as List<Object?>? ?? const [])) d(f)],
      hdr: [for (final h in (m['hdr'] as List<Object?>? ?? const [])) h! as String],
      colorAmplio: m['colorAmplio'] == true,
      brillo: (m['brillo'] as num?)?.toInt(),
      brilloAuto: m['brilloAuto'] as bool?,
    );
  }

  Bateria _bateria(Map<String, Object?> m) {
    return Bateria(
      nivel: _i(m['nivel']),
      temperaturaC: (m['temperatura'] as num?)?.toDouble() ?? 0,
      salud: SaludBateria.values.asNameMap()[m['salud']] ?? SaludBateria.desconocida,
      estado: EstadoCarga.values.asNameMap()[m['estado']] ?? EstadoCarga.desconocido,
      conectado: m['conectado'] as String?,
      voltajeMv: (m['voltaje'] as num?)?.toInt(),
      tecnologia: m['tecnologia'] as String?,
      ciclos: (m['ciclos'] as num?)?.toInt(),
    );
  }

  @override
  Future<Hardware> hardware() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('hardware') ?? {};
    return Hardware(
      nucleos: _i(m['nucleos']),
      frecuenciasMhz: [for (final f in (m['frecuenciasMhz'] as List<Object?>? ?? const [])) (f! as num).toInt()],
      chip: m['chip'] as String? ?? '',
      kernel: m['kernel'] as String? ?? '',
      sensores: [for (final x in (m['sensores'] as List<Object?>? ?? const [])) x! as String],
      refrescoHz: (m['refrescoHz'] as num?)?.toDouble() ?? 0,
      abis: [for (final x in (m['abis'] as List<Object?>? ?? const [])) x! as String],
      refrescoMaxHz: (m['refrescoMaxHz'] as num?)?.toDouble() ?? 0,
    );
  }

  @override
  Future<InfoDispositivo> info() async {
    final m = await canalDispositivo.invokeMapMethod<String, Object?>('info') ?? {};
    return InfoDispositivo(
      fabricante: m['fabricante'] as String? ?? '',
      modelo: m['modelo'] as String? ?? '',
      android: m['android'] as String? ?? '',
      sdk: _i(m['sdk']),
      abi: m['abi'] as String? ?? '',
      pantalla: m['pantalla'] as String? ?? '',
    );
  }

  @override
  Future<String> historialBateria() async => await canalDispositivo.invokeMethod<String>('historialBateria') ?? '';

  @override
  Future<void> activarHistorialBateria(bool si) => canalDispositivo.invokeMethod('historialBateriaActivar', {'si': si});

  @override
  Future<String?> ultimoError() => canalDispositivo.invokeMethod<String>('ultimoError');
}

List<ArchivoMedio> _lista(List<Object?>? l) =>
    [for (final m in l ?? const []) ArchivoMedio.fromMap(m! as Map<Object?, Object?>)];

class ServicioMediosCanal implements ServicioMedios {
  @override
  Future<List<ResumenCategoria>> categorias() async {
    final l = await canalMedios.invokeListMethod<Object?>('categorias') ?? [];
    return [
      for (final o in l)
        if (o case final Map<Object?, Object?> m)
          ResumenCategoria(
            categoria: Categoria.values.byName(m['categoria']! as String),
            bytes: _i(m['bytes']),
            cantidad: _i(m['cantidad']),
            parcial: m['parcial'] == true,
          ),
    ];
  }

  @override
  Future<List<ArchivoMedio>> archivosGrandes(int minBytes, {int limite = 300}) async => _lista(
        await canalMedios.invokeListMethod<Object?>('archivosGrandes', {'minBytes': minBytes, 'limite': limite}),
      );

  @override
  Future<List<ArchivoMedio>> capturas() async => _lista(await canalMedios.invokeListMethod<Object?>('capturas'));

  @override
  Future<List<ArchivoMedio>> videosAnteriores(DateTime antesDe) async => _lista(
        await canalMedios.invokeListMethod<Object?>('videosAnteriores', {'antesDe': antesDe.millisecondsSinceEpoch}),
      );

  @override
  Future<List<ArchivoMedio>> imagenes() async => _lista(await canalMedios.invokeListMethod<Object?>('imagenes'));

  @override
  Future<List<int>?> miniatura(String uri, int lado) =>
      canalMedios.invokeMethod<Uint8List>('miniatura', {'uri': uri, 'lado': lado});

  @override
  Future<List<ArchivoMedio>> borrar(List<ArchivoMedio> archivos) async {
    final borrados = await canalAcciones.invokeListMethod<String>(
          'borrar',
          {'uris': [for (final a in archivos) a.uri]},
        ) ??
        const [];
    final set = borrados.toSet();
    return [for (final a in archivos) if (set.contains(a.uri)) a];
  }

  @override
  Future<void> abrir(ArchivoMedio archivo) =>
      canalAcciones.invokeMethod('abrir', {'uri': archivo.uri, 'mime': archivo.mime});

  @override
  Future<List<ArchivoMedio>> whatsapp() async => _lista(await canalMedios.invokeListMethod<Object?>('whatsapp'));
}

/// Fuente del análisis: la usa el isolate a través de BackgroundIsolateBinaryMessenger.
class FuenteAnalisisCanal implements FuenteAnalisis {
  @override
  Future<String?> huella(String uri) async {
    try {
      return await canalMedios.invokeMethod<String>('huella', {'uri': uri});
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<List<int>?> grises(String uri, int ancho, int alto) async {
    try {
      return await canalMedios.invokeMethod<Uint8List>('grises', {'uri': uri, 'ancho': ancho, 'alto': alto});
    } on PlatformException {
      return null;
    }
  }
}

class ServicioAppsCanal implements ServicioApps {
  @override
  Future<bool> tieneAccesoUso() async => await canalApps.invokeMethod<bool>('tieneAccesoUso') ?? false;

  @override
  Future<void> abrirAjustesAccesoUso() => canalAcciones.invokeMethod('abrirAccesoUso');

  @override
  Future<void> abrirInfoApp(String paquete) => canalAcciones.invokeMethod('abrirInfoApp', {'paquete': paquete});

  @override
  Future<List<UsoApp>> juegos() async {
    final l = await canalApps.invokeListMethod<Object?>('juegos') ?? [];
    return [
      for (final o in l)
        if (o case final Map<Object?, Object?> m)
          UsoApp(
            paquete: m['paquete']! as String,
            nombre: m['nombre'] as String? ?? m['paquete']! as String,
            tiempoPrimerPlanoMs: 0,
            icono: m['icono'] as Uint8List?,
          ),
    ];
  }

  @override
  Future<bool> desinstalar(String paquete) async =>
      await canalAcciones.invokeMethod<bool>('desinstalar', {'paquete': paquete}) ?? false;

  @override
  Future<List<UsoApp>> uso(DateTime desde) async {
    final l = await canalApps.invokeListMethod<Object?>('uso', {'desde': desde.millisecondsSinceEpoch}) ?? [];
    return [
      for (final o in l)
        if (o case final Map<Object?, Object?> m)
          UsoApp(
            paquete: m['paquete']! as String,
            nombre: m['nombre'] as String? ?? m['paquete']! as String,
            tiempoPrimerPlanoMs: _i(m['tiempo']),
            bytesApp: (m['bytesApp'] as num?)?.toInt(),
            bytesDatos: (m['bytesDatos'] as num?)?.toInt(),
            bytesCache: (m['bytesCache'] as num?)?.toInt(),
            ultimoUso: _i(m['ultimoUso']) > 0 ? DateTime.fromMillisecondsSinceEpoch(_i(m['ultimoUso'])) : null,
            icono: m['icono'] as Uint8List?,
            sistema: m['sistema'] == true,
          ),
    ];
  }
}

const canalRevision = MethodChannel('optimo/revision');

class ServicioRevisionCanal implements ServicioRevision {
  @override
  Future<EstadoSistema> estado() async {
    final m = await canalRevision.invokeMapMethod<String, Object?>('estado') ?? {};
    final parche = m['parche'] as String?;
    return EstadoSistema(
      animaciones: [for (final x in (m['animaciones'] as List<Object?>? ?? const [])) (x! as num).toDouble()],
      ahorroBateria: m['ahorroBateria'] == true,
      termico: (m['termico'] as num?)?.toInt() ?? -1,
      fondoAnimado: m['fondoAnimado'] == true,
      parcheSeguridad: parche == null || parche.isEmpty ? null : DateTime.tryParse(parche),
      encendido: Duration(milliseconds: _i(m['encendidoMs'])),
      desarrollador: m['desarrollador'] == true,
      puedeEscribir: m['puedeEscribir'] == true,
    );
  }

  @override
  Future<bool> fijarAnimaciones(double escala) async =>
      await canalRevision.invokeMethod<bool>('fijarAnimaciones', {'escala': escala}) ?? false;

  @override
  Future<void> abrirAjuste(AjusteSistema ajuste) => canalAcciones.invokeMethod('abrirAjuste', {'ajuste': ajuste.name});

  @override
  Future<void> mantenerPantallaEncendida(bool si) => canalAcciones.invokeMethod('pantallaEncendida', {'si': si});
}
