/// Perfiles de ajustes del sistema (con Shizuku). Todo es reversible: antes del primer cambio
/// se guardan los valores originales.
library;

enum Perfil { juegos, diario, ahorro }

/// Claves de Settings con su espacio de nombres ("global:" o "system:"). Mismas que en Kotlin.
abstract final class ClaveSistema {
  static const animador = 'global:animator_duration_scale';
  static const transicion = 'global:transition_animation_scale';
  static const ventana = 'global:window_animation_scale';
  static const datosSiempre = 'global:mobile_data_always_on';
  static const dnsModo = 'global:private_dns_mode';
  static const dnsServidor = 'global:private_dns_specifier';
  static const ahorro = 'global:low_power';
  static const refrescoMax = 'system:peak_refresh_rate';
  static const refrescoMin = 'system:min_refresh_rate';

  static const todas = [animador, transicion, ventana, datosSiempre, dnsModo, dnsServidor, ahorro, refrescoMax, refrescoMin];
  static const animaciones = [animador, transicion, ventana];
}

class CambioAjuste {
  const CambioAjuste(this.clave, this.valor);
  final String clave;

  /// null = quitar el valor (vuelve al comportamiento del fabricante).
  final String? valor;

  @override
  bool operator ==(Object other) => other is CambioAjuste && other.clave == clave && other.valor == valor;
  @override
  int get hashCode => Object.hash(clave, valor);
  @override
  String toString() => '$clave=$valor';
}

class DescripcionPerfil {
  const DescripcionPerfil(this.titulo, this.resumen, this.efectos, this.costo);
  final String titulo;
  final String resumen;
  final List<String> efectos;

  /// Lo que se sacrifica (siempre hay algo).
  final String costo;
}

String _hz(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

DescripcionPerfil describirPerfil(Perfil p, {required double refrescoMaxHz}) {
  final alto = refrescoMaxHz > 61;
  final hz = _hz(refrescoMaxHz);
  return switch (p) {
    Perfil.juegos => DescripcionPerfil(
        'Juegos',
        'Máxima fluidez mientras juegas.',
        [
          if (alto) 'Pantalla fija a $hz Hz (sin bajar el refresco)',
          'Animaciones del sistema a 0,5x',
          'Datos móviles siempre listos: cambio más rápido entre Wi-Fi y datos',
          'Ahorro de batería desactivado (no limita el procesador)',
          'Modo rendimiento en los juegos que elijas (Android 12+)',
        ],
        'Gasta más batería y el teléfono se calienta antes.',
      ),
    Perfil.diario => DescripcionPerfil(
        'Uso diario',
        'Equilibrio entre fluidez y batería.',
        [
          if (alto) 'Refresco hasta $hz Hz, y baja cuando no hace falta',
          'Animaciones del sistema a 0,5x',
          'Datos móviles y ahorro de batería como los dejó el fabricante',
        ],
        'Prácticamente ninguno: es la configuración recomendada.',
      ),
    Perfil.ahorro => const DescripcionPerfil(
        'Ahorro de batería',
        'Que la carga dure lo más posible.',
        [
          'Pantalla a 60 Hz',
          'Animaciones del sistema a 0,5x (menos cuadros que dibujar)',
          'Datos móviles se apagan cuando hay Wi-Fi',
          'Ahorro de batería de Android activado',
        ],
        'El teléfono se ve menos fluido y algunas apps se actualizan con retraso.',
      ),
  };
}

/// Cambios que aplica cada perfil.
List<CambioAjuste> cambiosDePerfil(Perfil p, {required double refrescoMaxHz, required Map<String, String?> originales}) {
  final alto = refrescoMaxHz > 61;
  final max = _hz(refrescoMaxHz);
  final anim = [for (final c in ClaveSistema.animaciones) CambioAjuste(c, '0.5')];
  return switch (p) {
    Perfil.juegos => [
        ...anim,
        if (alto) CambioAjuste(ClaveSistema.refrescoMax, max),
        if (alto) CambioAjuste(ClaveSistema.refrescoMin, max),
        const CambioAjuste(ClaveSistema.datosSiempre, '1'),
        const CambioAjuste(ClaveSistema.ahorro, '0'),
      ],
    Perfil.diario => [
        ...anim,
        if (alto) CambioAjuste(ClaveSistema.refrescoMax, max),
        // el mínimo, los datos y el ahorro vuelven a como estaban antes de Optimo
        CambioAjuste(ClaveSistema.refrescoMin, originales[ClaveSistema.refrescoMin]),
        CambioAjuste(ClaveSistema.datosSiempre, originales[ClaveSistema.datosSiempre]),
        CambioAjuste(ClaveSistema.ahorro, originales[ClaveSistema.ahorro] ?? '0'),
      ],
    Perfil.ahorro => [
        ...anim,
        const CambioAjuste(ClaveSistema.refrescoMax, '60'),
        const CambioAjuste(ClaveSistema.refrescoMin, '60'),
        const CambioAjuste(ClaveSistema.datosSiempre, '0'),
        const CambioAjuste(ClaveSistema.ahorro, '1'),
      ],
  };
}

/// DNS privado: proveedores conocidos.
enum OpcionDns { original, cloudflare, google, adguard, quad9, desactivado }

const nombresDns = {
  OpcionDns.original: 'Como estaba',
  OpcionDns.cloudflare: 'Cloudflare (rápido)',
  OpcionDns.google: 'Google',
  OpcionDns.adguard: 'AdGuard (bloquea anuncios)',
  OpcionDns.quad9: 'Quad9 (bloquea sitios maliciosos)',
  OpcionDns.desactivado: 'Desactivado',
};

const _servidores = {
  OpcionDns.cloudflare: 'one.one.one.one',
  OpcionDns.google: 'dns.google',
  OpcionDns.adguard: 'dns.adguard-dns.com',
  OpcionDns.quad9: 'dns.quad9.net',
};

List<CambioAjuste> cambiosDns(OpcionDns o, Map<String, String?> originales) => switch (o) {
      OpcionDns.original => [
          CambioAjuste(ClaveSistema.dnsModo, originales[ClaveSistema.dnsModo]),
          CambioAjuste(ClaveSistema.dnsServidor, originales[ClaveSistema.dnsServidor]),
        ],
      OpcionDns.desactivado => const [CambioAjuste(ClaveSistema.dnsModo, 'off')],
      _ => [CambioAjuste(ClaveSistema.dnsServidor, _servidores[o]), const CambioAjuste(ClaveSistema.dnsModo, 'hostname')],
    };

/// Qué opción de DNS corresponde a los valores actuales.
OpcionDns dnsActual(Map<String, String?> v) {
  if (v[ClaveSistema.dnsModo] == 'off') return OpcionDns.desactivado;
  if (v[ClaveSistema.dnsModo] == 'hostname') {
    for (final e in _servidores.entries) {
      if (e.value == v[ClaveSistema.dnsServidor]) return e.key;
    }
  }
  return OpcionDns.original;
}

/// Cambios para volver todo a los valores guardados antes de usar los perfiles.
List<CambioAjuste> cambiosRestaurar(Map<String, String?> originales) => [
      for (final c in ClaveSistema.todas)
        if (originales.containsKey(c)) CambioAjuste(c, originales[c]),
    ];
