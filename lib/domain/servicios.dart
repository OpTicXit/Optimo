import 'entidades.dart';
import 'logica/bateria_salud.dart';
import 'logica/juego.dart';
import 'logica/rendimiento.dart';
import 'logica/pantalla.dart';

/// Contratos con la plataforma (Android). Las implementaciones reales usan
/// canales nativos (data/); las pruebas usan versiones falsas.
abstract class ServicioDispositivo {
  Future<Almacenamiento> almacenamiento();
  Future<Memoria> memoria();
  Future<Bateria> bateria();
  Future<InfoDispositivo> info();
  Future<Hardware> hardware();
  Future<DetalleBateria> bateriaDetalle();
  Future<InfoPantalla> pantalla();

  /// Historial de batería guardado por Android (csv, ver historial_bateria.dart). Vacío si está apagado.
  Future<String> historialBateria();

  /// Enciende o apaga el registro cada 15 minutos. Al apagarlo se borra lo guardado.
  Future<void> activarHistorialBateria(bool si);

  /// Detalle del último cierre inesperado de Optimo (se borra al leerlo). null si no hubo.
  Future<String?> ultimoError();
}

abstract class ServicioMedios {
  Future<List<ResumenCategoria>> categorias();
  Future<List<ArchivoMedio>> archivosGrandes(int minBytes, {int limite = 300});
  Future<List<ArchivoMedio>> capturas();
  Future<List<ArchivoMedio>> videosAnteriores(DateTime antesDe);
  Future<List<ArchivoMedio>> imagenes();

  /// Fotos, videos y audios de WhatsApp que Android deja ver. "carpeta" lleva la ruta.
  Future<List<ArchivoMedio>> whatsapp();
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

  /// Abre el diálogo de desinstalación del sistema. true si el usuario la desinstaló.
  Future<bool> desinstalar(String paquete);

  /// Juegos instalados (para el modo de juego).
  Future<List<UsoApp>> juegos();
}

/// Shizuku (opcional): borrar la caché de todas las apps con un comando de ADB.
abstract class ServicioCache {
  Future<EstadoShizuku> estado();
  Future<bool> pedirPermiso();

  /// Ejecuta `pm trim-caches`. true si Android aceptó el comando.
  Future<bool> borrarTodo();

  /// Ejecuta uno de los comandos permitidos.
  Future<ResultadoComando> ejecutar(ComandoShizuku comando);

  /// Lee ajustes del sistema permitidos ("global:clave"). null si Shizuku no está listo.
  Future<Map<String, String?>?> leerAjustes(List<String> claves);

  /// Escribe un ajuste permitido (null = quitarlo). false si no se pudo.
  Future<bool> escribirAjuste(String clave, String? valor);

  /// Modo de juego de Android 12+: "performance", "standard" o "battery".
  Future<bool> modoJuego(String paquete, String modo);

  /// Abre Shizuku si está instalado; si no, su página en Google Play.
  Future<void> abrirShizuku({required bool instalado});
}

enum OrigenActualizacion { play, github, ninguno }

class EstadoActualizacion {
  const EstadoActualizacion({
    required this.disponible,
    required this.desdePlay,
    this.versionDisponible,
    this.origen,
    this.version,
    this.notas,
    this.tamano,
    this.urlApk,
  });
  final bool disponible;

  /// false si la app no se instaló desde Google Play.
  final bool desdePlay;
  final int? versionDisponible;

  /// De dónde llega la actualización (Play, el actualizador de GitHub o ninguno).
  final OrigenActualizacion? origen;

  /// "1.3.0" (variante GitHub).
  final String? version;
  final String? notas;
  final int? tamano;
  final String? urlApk;

  OrigenActualizacion get via => origen ?? (desdePlay ? OrigenActualizacion.play : OrigenActualizacion.ninguno);
}

/// Resultado de intentar instalar una actualización descargada (variante GitHub).
enum ResultadoInstalacion { iniciada, faltaPermiso, firmaDistinta, error }

abstract class ServicioActualizaciones {
  /// (nombre, compilación), p. ej. ("1.1.0", "12").
  Future<(String, String)> versionActual();
  Future<EstadoActualizacion> buscar();

  /// Actualización dentro de la app con Google Play.
  Future<bool> actualizar();

  /// Variante GitHub: descarga el APK nuevo (con progreso 0-1) y abre el instalador de Android.
  Future<ResultadoInstalacion> descargarEInstalar(EstadoActualizacion e, {void Function(double)? progreso}) async =>
      ResultadoInstalacion.error;

  /// Abre la página de versiones (para las versiones de prueba).
  Future<void> abrirPaginaVersiones();
}

/// Pantallas de Ajustes del sistema que Optimo puede abrir.
enum AjusteSistema { desarrollador, accesibilidad, ahorroBateria, almacenamiento, actualizacion, infoDispositivo, fondo, pantalla, usoBateria, bluetooth }

abstract class ServicioRevision {
  Future<EstadoSistema> estado();

  /// Modo avanzado: cambia la escala de las 3 animaciones. false si falta el permiso de ADB.
  Future<bool> fijarAnimaciones(double escala);
  Future<void> abrirAjuste(AjusteSistema ajuste);

  /// Evita que la pantalla se apague mientras corre una prueba o un arreglo.
  Future<void> mantenerPantallaEncendida(bool si);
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

/// Listas de `pm list packages` (salida cruda; la interpreta debloat.dart).
class ListasPaquetes {
  const ListasPaquetes({required this.activas, required this.desactivadas, required this.todas, required this.usuario});
  final Set<String> activas, desactivadas, todas, usuario;
}

enum AccionPaquete { desactivar, activar, quitar, restaurar, restringir, permitir, compilarMaximo, compilarNormal }

/// Rendimiento: lecturas del sistema (sin permisos) y acciones sobre apps (con Shizuku).
abstract class ServicioRendimiento {
  Future<EstadoRendimiento> estado();

  /// null si Shizuku no está listo.
  Future<ListasPaquetes?> listas();

  /// false si Android o la lista cerrada de Optimo no lo permitió.
  Future<bool> accion(AccionPaquete accion, String paquete);

  /// Paquete → true si tiene el segundo plano restringido. null si Shizuku no está listo.
  Future<Map<String, bool>?> segundoPlano(List<String> paquetes);

  /// Valor de zen_mode (0 apagado, 1 prioridad, 2 silencio, 3 alarmas). null si no se pudo leer.
  Future<String?> leerNoMolestar();

  /// "priority", "alarms", "none" u "off". Necesita Shizuku.
  Future<bool> noMolestar(String modo);

  /// null si Shizuku no está listo.
  Future<ResolucionPantalla?> leerResolucion();

  /// `tamano`: "reset" o "AxB". `densidad`: "reset" o un número.
  Future<bool> fijarResolucion(String tamano, String densidad);

  Future<bool> abrirApp(String paquete);
}

/// Mediciones del benchmark (corren en hilos aparte).
abstract class ServicioBenchmark {
  /// Operaciones de un núcleo durante [d].
  Future<int> cpuUnNucleo(Duration d);

  /// Operaciones de todos los núcleos a la vez durante [d].
  Future<int> cpuMultinucleo(Duration d);

  /// GB/s copiando memoria.
  Future<double> memoria(Duration d);

  /// Escritura secuencial (MB/s) y aleatoria de 4 KB (operaciones/s). null si no hay espacio.
  Future<(double, int)?> almacenamiento();
}
