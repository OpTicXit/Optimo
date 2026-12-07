/// Entidades de Optimo (Dart puro).
library;

class Almacenamiento {
  const Almacenamiento({required this.total, required this.libre});
  final int total;
  final int libre;
  int get usado => total - libre;
  double get fraccionUsada => total == 0 ? 0 : usado / total;
}

class Memoria {
  const Memoria({required this.total, required this.disponible, required this.baja});
  final int total;
  final int disponible;
  final bool baja;
  int get enUso => total - disponible;
  double get fraccionEnUso => total == 0 ? 0 : enUso / total;
}

enum SaludBateria { buena, sobrecalentada, muerta, sobrevoltaje, fallo, fria, desconocida }

enum EstadoCarga { cargando, descargando, completa, sinCargar, desconocido }

class Bateria {
  const Bateria({
    required this.nivel,
    required this.temperaturaC,
    required this.salud,
    required this.estado,
    required this.conectado,
    this.voltajeMv,
    this.tecnologia,
    this.ciclos,
  });

  /// 0-100
  final int nivel;
  final double temperaturaC;
  final SaludBateria salud;
  final EstadoCarga estado;

  /// "ac", "usb", "inalambrico" o null si no está conectado.
  final String? conectado;
  final int? voltajeMv;
  final String? tecnologia;
  final int? ciclos;

  bool get cargando => estado == EstadoCarga.cargando;
}

class InfoDispositivo {
  const InfoDispositivo({
    required this.fabricante,
    required this.modelo,
    required this.android,
    required this.sdk,
    required this.abi,
    required this.pantalla,
  });
  final String fabricante, modelo, android, abi, pantalla;
  final int sdk;
}

enum TipoMedio { imagen, video, audio, documento, otro }

/// Un archivo indexado por MediaStore.
class ArchivoMedio {
  const ArchivoMedio({
    required this.id,
    required this.uri,
    required this.nombre,
    required this.tamano,
    required this.fecha,
    required this.tipo,
    this.mime,
    this.ancho,
    this.alto,
    this.carpeta,
  });

  final int id;
  final String uri;
  final String nombre;
  final int tamano;
  final DateTime fecha;
  final TipoMedio tipo;
  final String? mime;
  final int? ancho, alto;
  final String? carpeta;

  int get pixeles => (ancho ?? 0) * (alto ?? 0);

  factory ArchivoMedio.fromMap(Map<Object?, Object?> m) => ArchivoMedio(
        id: (m['id'] as num).toInt(),
        uri: m['uri'] as String,
        nombre: (m['nombre'] as String?) ?? 'Sin nombre',
        tamano: (m['tamano'] as num?)?.toInt() ?? 0,
        fecha: DateTime.fromMillisecondsSinceEpoch((m['fecha'] as num?)?.toInt() ?? 0),
        tipo: TipoMedio.values.asNameMap()[m['tipo']] ?? TipoMedio.otro,
        mime: m['mime'] as String?,
        ancho: (m['ancho'] as num?)?.toInt(),
        alto: (m['alto'] as num?)?.toInt(),
        carpeta: m['carpeta'] as String?,
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'uri': uri,
        'nombre': nombre,
        'tamano': tamano,
        'fecha': fecha.millisecondsSinceEpoch,
        'tipo': tipo.name,
        'mime': mime,
        'ancho': ancho,
        'alto': alto,
        'carpeta': carpeta,
      };

  @override
  bool operator ==(Object other) => other is ArchivoMedio && other.uri == uri;
  @override
  int get hashCode => uri.hashCode;
}

enum Categoria { fotos, videos, audio, documentos, descargas }

class ResumenCategoria {
  const ResumenCategoria({
    required this.categoria,
    required this.bytes,
    required this.cantidad,
    this.parcial = false,
  });
  final Categoria categoria;
  final int bytes;
  final int cantidad;

  /// true si Android no deja ver todos los archivos de esta categoría sin permisos especiales.
  final bool parcial;
}

class UsoApp {
  const UsoApp({
    required this.paquete,
    required this.nombre,
    required this.tiempoPrimerPlanoMs,
    this.bytesApp,
    this.bytesDatos,
    this.bytesCache,
    this.ultimoUso,
    this.icono,
    this.sistema = false,
  });
  final String paquete;
  final String nombre;
  final int tiempoPrimerPlanoMs;
  final int? bytesApp, bytesDatos, bytesCache;
  final DateTime? ultimoUso;
  final List<int>? icono; // PNG
  final bool sistema;

  int? get bytesTotal =>
      bytesApp == null ? null : bytesApp! + (bytesDatos ?? 0) + (bytesCache ?? 0);
}

enum OrigenLimpieza { archivosGrandes, duplicados, parecidas, capturas, videosAntiguos, categorias, apps, cache, whatsapp }

/// Una limpieza confirmada por el usuario en el diálogo del sistema.
class RegistroLimpieza {
  const RegistroLimpieza({
    required this.fecha,
    required this.bytes,
    required this.cantidad,
    required this.origen,
  });
  final DateTime fecha;
  final int bytes;
  final int cantidad;
  final OrigenLimpieza origen;

  Map<String, Object?> toJson() =>
      {'fecha': fecha.toIso8601String(), 'bytes': bytes, 'cantidad': cantidad, 'origen': origen.name};

  factory RegistroLimpieza.fromJson(Map<String, Object?> j) => RegistroLimpieza(
        fecha: DateTime.parse(j['fecha'] as String),
        bytes: (j['bytes'] as num).toInt(),
        cantidad: (j['cantidad'] as num).toInt(),
        origen: OrigenLimpieza.values.asNameMap()[j['origen']] ?? OrigenLimpieza.archivosGrandes,
      );
}

/// Estado del sistema para la "Revisión del teléfono".
class EstadoSistema {
  const EstadoSistema({
    required this.animaciones,
    required this.ahorroBateria,
    required this.termico,
    required this.fondoAnimado,
    required this.parcheSeguridad,
    required this.encendido,
    required this.desarrollador,
    required this.puedeEscribir,
  });

  /// Escalas de animación [animator, transiciones, ventanas]. 1.0 = normal.
  final List<double> animaciones;
  final bool ahorroBateria;

  /// PowerManager.THERMAL_STATUS_* (0 = normal ... 6 = apagado), -1 si Android no lo informa.
  final int termico;
  final bool fondoAnimado;

  /// "AAAA-MM-DD" o null.
  final DateTime? parcheSeguridad;
  final Duration encendido;
  final bool desarrollador;

  /// true si el usuario concedió WRITE_SECURE_SETTINGS por ADB (modo avanzado).
  final bool puedeEscribir;

  double get escalaAnimacion => animaciones.isEmpty ? 1 : animaciones.reduce((a, b) => a > b ? a : b);
}

class EstadoShizuku {
  const EstadoShizuku({required this.instalado, required this.activo, required this.permitido});
  final bool instalado;
  final bool activo;
  final bool permitido;
}

class Hardware {
  const Hardware({
    required this.nucleos,
    required this.frecuenciasMhz,
    required this.chip,
    required this.kernel,
    required this.sensores,
    required this.refrescoHz,
    required this.abis,
    this.refrescoMaxHz = 0,
  });
  final int nucleos;
  final List<int> frecuenciasMhz;
  final String chip;
  final String kernel;
  final List<String> sensores;
  final double refrescoHz;
  final List<String> abis;

  /// Máxima tasa de refresco que admite la pantalla.
  final double refrescoMaxHz;

  int? get frecuenciaMaxMhz => frecuenciasMhz.isEmpty ? null : frecuenciasMhz.reduce((a, b) => a > b ? a : b);
}

/// Comandos que Optimo puede pedirle a Shizuku (lista cerrada, definida también en Kotlin).
enum ComandoShizuku { borrarCaches, cerrarSegundoPlano, optimizarApps, animaciones05, animaciones1, concederAjustes }

class ResultadoComando {
  const ResultadoComando({required this.ok, required this.duracion});
  final bool ok;
  final Duration duracion;
}
