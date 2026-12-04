/// Guía honesta de las Opciones de desarrollador: qué vale la pena cambiar para juegos, red,
/// batería y pantalla, qué depende de tu uso y qué no conviene tocar.
///
/// Los nombres son los que muestra Android en español (pueden variar un poco según el fabricante).
library;

import 'perfiles.dart';

enum CategoriaDev { juegos, red, bateria, pantalla }

const nombresCategoriaDev = {
  CategoriaDev.juegos: 'Juegos',
  CategoriaDev.red: 'Red',
  CategoriaDev.bateria: 'Batería',
  CategoriaDev.pantalla: 'Pantalla y toque',
};

enum Veredicto { vale, depende, noTocar }

const nombresVeredicto = {
  Veredicto.vale: 'Vale la pena',
  Veredicto.depende: 'Depende de tu uso',
  Veredicto.noTocar: 'Mejor no tocarlo',
};

/// Cómo se controla desde Optimo.
enum TipoControl {
  /// Solo se explica; se cambia en las Opciones de desarrollador.
  ninguno,

  /// Un ajuste de encendido/apagado (con Shizuku).
  interruptor,

  /// Las tres escalas de animación a la vez (0, 0,5x o 1x).
  animaciones,

  /// "Forzar frecuencia de actualización máxima" (frecuencia mínima = máxima).
  refrescoMaximo,

  /// Se ajusta en la pantalla "Ajustes del sistema" (perfiles, DNS, modo de juego).
  enSistema,
}

class OpcionDev {
  const OpcionDev({
    required this.id,
    required this.nombre,
    required this.categoria,
    required this.veredicto,
    required this.queHace,
    required this.recomendacion,
    this.costo,
    this.tipo = TipoControl.ninguno,
    this.clave,
    this.valorEncendido = '1',
    this.valorApagado = '0',
    this.encendidoSinValor = false,
    this.recomendadoEncendido,
    this.minSdk = 0,
  });

  final String id;

  /// Nombre como aparece en Android.
  final String nombre;
  final CategoriaDev categoria;
  final Veredicto veredicto;
  final String queHace;

  /// Qué hacer, en una frase.
  final String recomendacion;

  /// Lo que se sacrifica, si algo.
  final String? costo;
  final TipoControl tipo;

  /// Clave de Settings ("global:..." o "system:..."), si Optimo puede cambiarla con Shizuku.
  final String? clave;
  final String valorEncendido;
  final String valorApagado;

  /// Si el ajuste no tiene valor guardado, Android lo trata como encendido.
  final bool encendidoSinValor;

  /// null si depende del uso.
  final bool? recomendadoEncendido;
  final int minSdk;

  /// Estado del interruptor con los valores leídos del sistema.
  bool encendido(Map<String, String?> valores) {
    final v = valores[clave];
    if (v == null) return encendidoSinValor;
    return v == valorEncendido;
  }

  /// El cambio que hay que escribir para dejarlo encendido o apagado.
  CambioAjuste cambio(bool encender) => CambioAjuste(clave!, encender ? valorEncendido : valorApagado);
}

/// Claves que la guía puede cambiar (además de las de los perfiles). Mismas que en Kotlin.
abstract final class ClaveDev {
  static const limitarBusquedaWifi = 'global:wifi_scan_throttle_enabled';
  static const sinAceleracionTethering = 'global:tether_offload_disabled';
  static const bateriaAdaptable = 'global:adaptive_battery_management_enabled';
  static const mostrarToques = 'system:show_touches';
  static const ubicacionPuntero = 'system:pointer_location';
  static const retrasoPresionar = 'secure:long_press_timeout';

  static const todas = [limitarBusquedaWifi, sinAceleracionTethering, bateriaAdaptable, mostrarToques, ubicacionPuntero, retrasoPresionar];
}

/// Todas las claves que Optimo puede cambiar y restaurar.
const clavesRestaurables = [...ClaveSistema.todas, ...ClaveDev.todas];

const opcionesDesarrollador = <OpcionDev>[
  // --- Juegos ---
  OpcionDev(
    id: 'animaciones',
    nombre: 'Escala de animación de ventana, de transición y de duración del animador',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.vale,
    queHace: 'Controla cuánto duran las animaciones al abrir apps, cambiar de pantalla y desplegar menús.',
    recomendacion: 'Ponlas en 0,5x: todo se siente más ágil y no pierdes nada. Sin animación es más brusco.',
    costo: 'Ninguno. No acelera el procesador ni los juegos; acorta las esperas visuales.',
    tipo: TipoControl.animaciones,
  ),
  OpcionDev(
    id: 'refrescoMaximo',
    nombre: 'Forzar frecuencia de actualización máxima',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.depende,
    queHace: 'Mantiene la pantalla siempre a su máximo de Hz (90, 120, 144…) en lugar de bajar cuando no hay movimiento.',
    recomendacion: 'Actívalo mientras juegas si notas que la pantalla baja de Hz; apágalo después.',
    costo: 'Gasta bastante más batería. El juego decide igual cuántos cuadros dibuja.',
    tipo: TipoControl.refrescoMaximo,
    minSdk: 30,
  ),
  OpcionDev(
    id: 'modoJuego',
    nombre: 'Modo de juego (Game Mode)',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.vale,
    queHace: 'Le dice a Android que priorice el rendimiento o la batería en cada juego (Android 12 o superior).',
    recomendacion: 'Ponlo en "Rendimiento" en tus juegos desde Ajustes del sistema.',
    costo: 'Más calor y consumo mientras juegas. Cuánto se nota depende del juego y del fabricante.',
    tipo: TipoControl.enSistema,
    minSdk: 31,
  ),
  OpcionDev(
    id: 'msaa',
    nombre: 'Forzar MSAA 4x',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.depende,
    queHace: 'Suaviza los bordes en juegos antiguos hechos con OpenGL ES 2.0. Los juegos modernos lo ignoran.',
    recomendacion: 'Déjalo apagado, salvo que un juego viejo se vea con bordes dentados y te sobre rendimiento.',
    costo: 'Menos cuadros por segundo, más calor y más batería.',
  ),
  OpcionDev(
    id: 'controlador',
    nombre: 'Preferencias del controlador de gráficos',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.depende,
    queHace: 'En algunos teléfonos permite usar un controlador de GPU más nuevo para juegos concretos.',
    recomendacion: 'Úsalo solo si el fabricante ofrece "controlador de juegos" y un juego tiene fallos gráficos.',
    costo: 'Puede causar cierres en otros juegos. Pruébalo de a uno.',
  ),
  OpcionDev(
    id: 'superposiciones',
    nombre: 'Inhabilitar superposiciones de hardware',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.noTocar,
    queHace: 'Obliga a la GPU a componer toda la pantalla en vez de usar el hardware dedicado.',
    recomendacion: 'Déjalo apagado: no mejora los juegos actuales y gasta más batería.',
    costo: 'Más consumo y calor. Además se apaga solo al reiniciar.',
  ),
  OpcionDev(
    id: 'limiteProcesos',
    nombre: 'Límite de procesos en segundo plano',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.noTocar,
    queHace: 'Cierra las apps en cuanto dejas de usarlas.',
    recomendacion: 'Déjalo en "Límite estándar". Android ya libera memoria cuando un juego la necesita.',
    costo: 'Las apps se recargan desde cero, llegan notificaciones tarde y se gasta más batería.',
  ),
  OpcionDev(
    id: 'noMantener',
    nombre: 'No mantener actividades',
    categoria: CategoriaDev.juegos,
    veredicto: Veredicto.noTocar,
    queHace: 'Destruye cada pantalla de una app al salir de ella. Sirve para que los programadores prueben sus apps.',
    recomendacion: 'Déjalo apagado siempre.',
    costo: 'Pierdes lo que estabas haciendo al cambiar de app y todo carga más lento.',
  ),
  // --- Red ---
  OpcionDev(
    id: 'datosSiempre',
    nombre: 'Datos móviles siempre activos',
    categoria: CategoriaDev.red,
    veredicto: Veredicto.depende,
    queHace: 'Mantiene los datos móviles listos aunque estés en Wi-Fi, para pasar a datos sin cortes si el Wi-Fi falla.',
    recomendacion: 'Actívalo si juegas en línea o haces llamadas por internet con Wi-Fi inestable. Si no, apágalo.',
    costo: 'Algo más de batería.',
    tipo: TipoControl.interruptor,
    clave: ClaveSistema.datosSiempre,
    encendidoSinValor: true,
  ),
  OpcionDev(
    id: 'dns',
    nombre: 'DNS privado',
    categoria: CategoriaDev.red,
    veredicto: Veredicto.vale,
    queHace: 'Resuelve las direcciones de internet con un servidor rápido y cifrado (está en Ajustes › Red).',
    recomendacion: 'Cloudflare suele ser el más rápido; AdGuard además bloquea anuncios. Elígelo en Ajustes del sistema.',
    costo: 'Ninguno. Si una red de trabajo o colegio no carga páginas, vuelve a "Como estaba".',
    tipo: TipoControl.enSistema,
    minSdk: 28,
  ),
  OpcionDev(
    id: 'limitarWifi',
    nombre: 'Limitación de búsqueda de Wi-Fi',
    categoria: CategoriaDev.red,
    veredicto: Veredicto.noTocar,
    queHace: 'Limita cuántas veces por minuto las apps pueden buscar redes Wi-Fi.',
    recomendacion: 'Déjalo activado. Desactivarlo no hace tu internet más rápido.',
    costo: 'Desactivado gasta más batería.',
    tipo: TipoControl.interruptor,
    clave: ClaveDev.limitarBusquedaWifi,
    encendidoSinValor: true,
    recomendadoEncendido: true,
    minSdk: 28,
  ),
  OpcionDev(
    id: 'tethering',
    nombre: 'Aceleración de hardware para conexión compartida',
    categoria: CategoriaDev.red,
    veredicto: Veredicto.noTocar,
    queHace: 'Usa el chip de red para compartir internet (zona Wi-Fi) en lugar del procesador.',
    recomendacion: 'Déjala activada. Apágala solo si la zona Wi-Fi se corta o no da internet.',
    costo: 'Apagada, compartir internet calienta más y gasta más batería.',
    tipo: TipoControl.interruptor,
    clave: ClaveDev.sinAceleracionTethering,
    // la clave dice "desactivada": encendido (aceleración activa) = 0
    valorEncendido: '0',
    valorApagado: '1',
    encendidoSinValor: true,
    recomendadoEncendido: true,
  ),
  OpcionDev(
    id: 'bluetooth',
    nombre: 'Códec de audio Bluetooth y calidad LDAC',
    categoria: CategoriaDev.red,
    veredicto: Veredicto.depende,
    queHace: 'Elige el formato de audio de tus audífonos. En LDAC, "Prioridad de conexión" reduce los cortes.',
    recomendacion: 'Si el sonido se corta jugando, elige "Prioridad de conexión" o el códec AAC/SBC. Se ve con los audífonos conectados.',
    costo: 'Un poco menos de calidad de sonido.',
  ),
  OpcionDev(
    id: 'registroWifi',
    nombre: 'Habilitar registro detallado de Wi-Fi',
    categoria: CategoriaDev.red,
    veredicto: Veredicto.noTocar,
    queHace: 'Guarda información técnica de cada conexión Wi-Fi para depurar errores.',
    recomendacion: 'Déjalo apagado: no mejora la señal ni la velocidad.',
    costo: 'Gasta batería y espacio.',
  ),
  // --- Batería ---
  OpcionDev(
    id: 'bateriaAdaptable',
    nombre: 'Batería adaptable',
    categoria: CategoriaDev.bateria,
    veredicto: Veredicto.vale,
    queHace: 'Aprende qué apps usas poco y limita lo que hacen en segundo plano (está en Ajustes › Batería).',
    recomendacion: 'Déjala activada.',
    costo: 'Alguna app poco usada puede avisarte con retraso.',
    tipo: TipoControl.interruptor,
    clave: ClaveDev.bateriaAdaptable,
    encendidoSinValor: true,
    recomendadoEncendido: true,
    minSdk: 28,
  ),
  OpcionDev(
    id: 'ahorro',
    nombre: 'Ahorro de batería',
    categoria: CategoriaDev.bateria,
    veredicto: Veredicto.depende,
    queHace: 'Limita el procesador, el refresco y las apps en segundo plano para que la carga dure más.',
    recomendacion: 'Úsalo cuando te quede poca batería o en un día largo. Apágalo para jugar.',
    costo: 'El teléfono va más lento y las apps se actualizan con retraso.',
    tipo: TipoControl.interruptor,
    clave: ClaveSistema.ahorro,
  ),
  OpcionDev(
    id: 'appsEnEspera',
    nombre: 'Apps en espera',
    categoria: CategoriaDev.bateria,
    veredicto: Veredicto.noTocar,
    queHace: 'Muestra en qué grupo de uso puso Android a cada app (activa, frecuente, rara…).',
    recomendacion: 'No lo cambies a mano: la Batería adaptable lo ajusta sola y mejor.',
    costo: 'Poner una app en "rara" puede hacer que no te lleguen sus mensajes.',
  ),
  // --- Pantalla y toque ---
  OpcionDev(
    id: 'mostrarToques',
    nombre: 'Mostrar toques',
    categoria: CategoriaDev.pantalla,
    veredicto: Veredicto.depende,
    queHace: 'Dibuja un círculo donde la pantalla detecta tu dedo.',
    recomendacion: 'Actívalo solo para comprobar si un toque se registra donde lo haces; luego apágalo.',
    costo: 'Molesta para el uso diario.',
    tipo: TipoControl.interruptor,
    clave: ClaveDev.mostrarToques,
  ),
  OpcionDev(
    id: 'ubicacionPuntero',
    nombre: 'Ubicación del puntero',
    categoria: CategoriaDev.pantalla,
    veredicto: Veredicto.depende,
    queHace: 'Muestra arriba las coordenadas y el trazo de cada toque, para ver saltos o toques fantasma.',
    recomendacion: 'Úsalo como diagnóstico junto con la prueba táctil de Optimo; luego apágalo.',
    costo: 'Tapa la parte de arriba de la pantalla.',
    tipo: TipoControl.interruptor,
    clave: ClaveDev.ubicacionPuntero,
  ),
];
