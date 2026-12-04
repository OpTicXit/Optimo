/// Salud y mantenimiento de la batería, con datos medidos por Android.
///
/// La capacidad real se estima con el contador de carga del sistema; no todos los teléfonos lo
/// informan bien, así que la estimación se descarta si no es creíble.
library;

import '../entidades.dart';

class DetalleBateria {
  const DetalleBateria({required this.bateria, this.capacidadDisenoMah, this.cargaActualMah, this.corrienteMa});
  final Bateria bateria;

  /// Capacidad de fábrica, según el perfil de energía del sistema.
  final int? capacidadDisenoMah;

  /// Carga que queda ahora (contador del sistema).
  final int? cargaActualMah;

  /// Corriente actual en mA (siempre positiva; el sentido lo da el estado de carga).
  final int? corrienteMa;

  int? get capacidadEstimadaMah => estimarCapacidad(cargaActualMah, bateria.nivel);

  /// Fracción de capacidad perdida (0-1), o null si no se puede calcular con confianza.
  double? get desgaste => calcularDesgaste(capacidadEstimadaMah, capacidadDisenoMah);
}

/// µA del sistema → mA. Algunos fabricantes informan ya en mA y otros con signo invertido.
int? normalizarCorriente(int? valor) {
  if (valor == null || valor == 0 || valor == -2147483648) return null;
  final a = valor.abs();
  return a > 20000 ? (a / 1000).round() : a;
}

/// µAh del sistema → mAh. Igual que la corriente, algunos teléfonos ya informan en mAh.
int? normalizarCarga(int? valor) {
  if (valor == null || valor <= 0 || valor == 2147483647) return null;
  return valor > 100000 ? (valor / 1000).round() : valor;
}

/// Capacidad total estimada = carga actual / nivel. Con nivel bajo el error es grande.
int? estimarCapacidad(int? cargaActualMah, int nivel) {
  if (cargaActualMah == null || cargaActualMah <= 0 || nivel < 15 || nivel > 100) return null;
  return (cargaActualMah * 100 / nivel).round();
}

double? calcularDesgaste(int? estimadaMah, int? disenoMah) {
  if (estimadaMah == null || disenoMah == null || disenoMah < 1000) return null;
  final relacion = estimadaMah / disenoMah;
  // Fuera de este rango el contador del teléfono no es confiable.
  if (relacion > 1.1 || relacion < 0.4) return null;
  return (1 - relacion).clamp(0, 1).toDouble();
}

enum NivelAviso { bien, atencion, alerta }

class ConsejoBateria {
  const ConsejoBateria(this.nivel, this.titulo, this.texto);
  final NivelAviso nivel;
  final String titulo;
  final String texto;
}

/// Consejos según el estado medido ahora. Primero lo urgente.
List<ConsejoBateria> consejosBateria(DetalleBateria d) {
  final b = d.bateria;
  final lista = <ConsejoBateria>[];
  if (b.temperaturaC >= 42) {
    lista.add(const ConsejoBateria(NivelAviso.alerta, 'La batería está muy caliente',
        'Deja de jugar o de cargar un rato, quita la funda y aléjalo del sol. El calor es lo que más desgasta la batería.'));
  } else if (b.temperaturaC >= 37) {
    lista.add(ConsejoBateria(NivelAviso.atencion, 'Batería tibia',
        b.cargando
            ? 'Mientras carga, evita jugar y quita la funda si se calienta. La carga rápida genera calor.'
            : 'Es normal al jugar o usar la cámara, pero si se mantiene, baja el brillo o descansa un rato.'));
  }
  switch (b.salud) {
    case SaludBateria.buena || SaludBateria.desconocida:
      break;
    case SaludBateria.fria:
      lista.add(const ConsejoBateria(NivelAviso.atencion, 'Batería fría',
          'Con frío la batería rinde menos y el porcentaje puede bajar de golpe. Se recupera al volver a temperatura normal.'));
    default:
      lista.add(const ConsejoBateria(NivelAviso.alerta, 'Android informa un problema en la batería',
          'Llévalo a revisar a un servicio técnico. Si la batería se ve hinchada, deja de usarlo y no lo cargues.'));
  }
  final desgaste = d.desgaste;
  if (desgaste != null && desgaste >= 0.2) {
    lista.add(ConsejoBateria(NivelAviso.atencion, 'Capacidad reducida (${(desgaste * 100).round()} %)',
        'Es normal después de unos 2 años o 500 ciclos. Si la carga ya no te alcanza para el día, considera cambiar la batería.'));
  }
  if (b.cargando && b.nivel >= 90) {
    lista.add(const ConsejoBateria(NivelAviso.bien, 'Ya casi está llena',
        'Si cargas de noche, activa la carga optimizada o la protección de batería de tu teléfono (en Ajustes › Batería): '
            'la deja en 80 % y la completa justo antes de que la uses.'));
  }
  if (!b.cargando && b.nivel <= 15) {
    lista.add(const ConsejoBateria(NivelAviso.atencion, 'Batería baja',
        'Cárgala pronto. Descargarla seguido hasta 0 % la desgasta más rápido.'));
  }
  return lista;
}

/// Hábitos que de verdad alargan la vida de la batería (y mitos que no).
const habitosBateria = [
  ('Mantenla entre 20 % y 80 %', 'Las baterías de litio sufren más en los extremos. No hace falta cargarla al 100 % todos los días.'),
  ('Activa la protección de carga', 'Casi todos los teléfonos actuales la traen ("Carga optimizada", "Proteger batería" o "Carga adaptable"). Es lo que más ayuda.'),
  ('Evita el calor', 'No juegues mientras carga, no la dejes al sol ni bajo la almohada. Quita la funda si se calienta.'),
  ('Usa un cargador de calidad', 'El original o uno certificado. Los genéricos pueden calentar la batería y causar toques fantasma en la pantalla.'),
  ('No hace falta "calibrarla" seguido', 'Descargarla a 0 % no la arregla: solo la desgasta. Si el porcentaje salta de golpe, basta recalibrar el indicador una vez (abajo te decimos cómo). Las apps que prometen "reparar la batería" no pueden hacerlo.'),
];

// --- Medición de carga y consumo ---

/// Mediana de las corrientes medidas (mA). null si hay menos de [minimo] lecturas válidas.
int? medianaCorriente(List<int?> muestras, {int minimo = 5}) {
  final v = [for (final m in muestras) if (m != null && m > 0) m]..sort();
  if (v.length < minimo) return null;
  final medio = v.length ~/ 2;
  return v.length.isOdd ? v[medio] : ((v[medio - 1] + v[medio]) / 2).round();
}

enum VelocidadCarga { lenta, normal, rapida }

/// Con menos de 700 mA es un cargador o cable de 5 W; sobre 1800 mA ya es carga rápida.
VelocidadCarga velocidadCarga(int ma) => ma < 700 ? VelocidadCarga.lenta : (ma < 1800 ? VelocidadCarga.normal : VelocidadCarga.rapida);

const textosVelocidad = {
  VelocidadCarga.lenta: ('Carga lenta', 'Prueba con otro cable y con el cargador original. Un cable dañado o un puerto USB de computadora cargan así.'),
  VelocidadCarga.normal: ('Carga normal', 'El cargador y el cable funcionan bien. Si tu teléfono admite carga rápida, el cargador original la daría.'),
  VelocidadCarga.rapida: ('Carga rápida', 'El cargador y el cable dan carga rápida. Genera más calor: no juegues mientras carga.'),
};

/// Horas para que se descargue con este consumo.
double? horasRestantes({required int? cargaMah, required int? consumoMa}) {
  if (cargaMah == null || consumoMa == null || cargaMah <= 0 || consumoMa <= 0) return null;
  return cargaMah / consumoMa;
}

/// Horas para llegar al 100 % con esta corriente. Aproximado: sobre 80 % la carga se hace más lenta.
double? horasParaLlenar({required int? capacidadMah, required int nivel, required int? cargaMa}) {
  if (capacidadMah == null || cargaMa == null || cargaMa <= 0 || nivel < 0 || nivel >= 100) return null;
  return capacidadMah * (100 - nivel) / 100 / cargaMa;
}

/// "2 h 15 min", "40 min".
String fmtHoras(double horas) {
  final min = (horas * 60).round();
  if (min < 60) return '$min min';
  final h = min ~/ 60, m = min % 60;
  return m == 0 ? '$h h' : '$h h $m min';
}

// --- Mantenimiento a fondo, paso a paso ---

enum AccionPaso { medir, usoBateria, ahorro, appsSinUso, actualizacion, temperatura }

class PasoBateria {
  const PasoBateria(this.accion, this.titulo, this.texto, this.boton);
  final AccionPaso accion;
  final String titulo, texto, boton;
}

const pasosBateria = [
  PasoBateria(AccionPaso.temperatura, 'Revisa la temperatura',
      'En reposo debe estar por debajo de 37 °C. Si está más caliente sin usarlo, alguna app trabaja de fondo.', 'Ver ahora'),
  PasoBateria(AccionPaso.usoBateria, 'Busca la app que más gasta',
      'En el uso de batería, si una app que casi no abres aparece arriba, restringe su uso en segundo plano o desinstálala.',
      'Abrir uso de batería'),
  PasoBateria(AccionPaso.ahorro, 'Activa la protección de carga',
      'Busca "Carga optimizada", "Proteger batería" o "Carga adaptable". Limita la carga al 80\u00A0% y es lo que más alarga su vida.',
      'Abrir ajustes de batería'),
  PasoBateria(AccionPaso.appsSinUso, 'Quita las apps que no usas',
      'Muchas apps se despiertan solas para sincronizar y mostrar notificaciones aunque no las abras.', 'Ver apps sin uso'),
  PasoBateria(AccionPaso.actualizacion, 'Actualiza el sistema',
      'Las actualizaciones corrigen consumos excesivos. Revisa también la tienda de apps.', 'Buscar actualización'),
  PasoBateria(AccionPaso.medir, 'Mide el cargador y el consumo',
      'En un minuto sabes si el cable carga como debe y cuánto dura la batería con uso ligero.', 'Medir'),
];

/// Recalibrar el indicador de porcentaje. Solo corrige la lectura, no la batería.
const pasosRecalibrar = [
  'Cárgalo hasta 100 % y déjalo conectado una hora más.',
  'Úsalo con normalidad hasta que baje a 5 % (no hace falta que se apague).',
  'Cárgalo de un tirón hasta 100 %, sin desconectarlo.',
];
