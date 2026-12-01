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

  /// Abre el diálogo del sistema para borrar. Devuelve true si el usuario aceptó.
  Future<bool> borrar(List<ArchivoMedio> archivos);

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

enum EstadoPermiso { concedido, parcial, denegado, bloqueado }

abstract class ServicioPermisos {
  /// Lectura de fotos, videos y audio (MediaStore).
  Future<EstadoPermiso> estadoMedios();
  Future<EstadoPermiso> pedirMedios();
  Future<void> abrirAjustesApp();
}

abstract class RepositorioHistorial {
  List<RegistroLimpieza> todos();
  Future<void> agregar(RegistroLimpieza r);
  Future<void> borrarTodo();
}
