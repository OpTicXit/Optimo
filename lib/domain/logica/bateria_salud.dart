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
  ('No hace falta "calibrarla"', 'Descargarla a 0 % y cargarla a 100 % no la arregla: solo la desgasta. Las apps que prometen "reparar la batería" no pueden hacerlo.'),
];
