import 'entidades.dart';

/// Contratos con la plataforma (Android). Las implementaciones reales usan
/// canales nativos (data/); las pruebas usan versiones falsas.
abstract class ServicioDispositivo {
  Future<Almacenamiento> almacenamiento();
  Future<Memoria> memoria();
  Future<Bateria> bateria();
  Future<InfoDispositivo> info();
}

abstract class ServicioMedios {
  Future<List<ResumenCategoria>> categorias();
  Future<List<ArchivoMedio>> archivosGrandes(int minBytes, {int limite = 300});
  Future<List<ArchivoMedio>> capturas();
  Future<List<ArchivoMedio>> videosAnteriores(DateTime antesDe);
  Future<List<ArchivoMedio>> imagenes();
  Future<List<int>?> miniatura(String uri, int lado);

  /// Borra con el diálogo del sistema (Android 11+). Devuelve los que se borraron
  /// (vacío si el usuario canceló).
  Future<List<ArchivoMedio>> borrar(List<ArchivoMedio> archivos);

  /// Abre el archivo con la app del sistema que corresponda.
  Future<void> abrir(ArchivoMedio archivo);
}

/// Fuente de datos para el análisis de duplicados (se usa desde un isolate).
abstract class FuenteAnalisis {
  /// Huella SHA-256 del contenido del archivo (hex).
  Future<String?> huella(String uri);

  /// Píxeles en escala de grises de la imagen reducida a `ancho` x `alto`.
  Future<List<int>?> grises(String uri, int ancho, int alto);
}

abstract class ServicioApps {
  Future<bool> tieneAccesoUso();
  Future<void> abrirAjustesAccesoUso();
  Future<List<UsoApp>> uso(DateTime desde);
  Future<void> abrirInfoApp(String paquete);
}

/// Pantallas de Ajustes del sistema que Optimo puede abrir.
enum AjusteSistema { desarrollador, accesibilidad, ahorroBateria, almacenamiento, actualizacion, infoDispositivo, fondo }

abstract class ServicioRevision {
  Future<EstadoSistema> estado();

  /// Modo avanzado: cambia la escala de las 3 animaciones. false si falta el permiso de ADB.
  Future<bool> fijarAnimaciones(double escala);
  Future<void> abrirAjuste(AjusteSistema ajuste);
}

enum EstadoPermiso { concedido, parcial, denegado, bloqueado }

abstract class ServicioPermisos {
  /// Lectura de fotos, videos y audio (MediaStore).
  Future<EstadoPermiso> estadoMedios();
  Future<EstadoPermiso> pedirMedios();
  Future<void> abrirAjustesApp();
}

/// Ejecuta el análisis de duplicados (en un isolate en la app real).
abstract class EjecutorAnalisis {
  /// Emite [ProgresoAnalisis] y termina con un [ResultadoDuplicados].
  Stream<Object> analizar(List<ArchivoMedio> imagenes, {int umbral = 6});
}

abstract class RepositorioHistorial {
  List<RegistroLimpieza> todos();
  Future<void> agregar(RegistroLimpieza r);
  Future<void> borrarTodo();
}
