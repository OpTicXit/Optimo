/// Debloat: apps preinstaladas que es seguro desactivar o quitar para el usuario.
///
/// Solo se ofrecen las de esta lista (revisada a mano); nunca apps críticas del sistema. Todo es
/// reversible: desactivar se deshace con "pm enable" y quitar con "cmd package install-existing".
/// Los mismos paquetes están en ShizukuHandler.kt (Android rechaza cualquier otro).
library;

class AppPreinstalada {
  const AppPreinstalada(this.paquete, this.nombre, this.marca, this.queHace, {this.nota});
  final String paquete;
  final String nombre;
  final String marca;
  final String queHace;

  /// Aviso antes de tocarla (algo que deja de funcionar).
  final String? nota;
}

enum EstadoPaquete { activa, desactivada, quitada }

const appsPreinstaladas = [
  // Meta
  AppPreinstalada('com.facebook.appmanager', 'Facebook App Manager', 'Meta', 'Actualiza en segundo plano las apps de Meta que vinieron instaladas.'),
  AppPreinstalada('com.facebook.services', 'Facebook Services', 'Meta', 'Servicios de fondo de Meta.'),
  AppPreinstalada('com.facebook.system', 'Facebook App Installer', 'Meta', 'Instala apps de Meta que el fabricante preinstaló.'),
  AppPreinstalada('com.facebook.katana', 'Facebook', 'Meta', 'La app de Facebook preinstalada.', nota: 'Si usas Facebook, no la quites.'),
  // Microsoft
  AppPreinstalada('com.microsoft.skydrive', 'OneDrive', 'Microsoft', 'Nube de Microsoft.', nota: 'Si respaldas fotos en OneDrive, déjala.'),
  AppPreinstalada('com.microsoft.office.officehubrow', 'Microsoft 365 (Office)', 'Microsoft', 'Documentos de Office.'),
  AppPreinstalada('com.linkedin.android', 'LinkedIn', 'Microsoft', 'Red social de empleo.'),
  // Otras preinstaladas
  AppPreinstalada('com.netflix.partner.activation', 'Netflix (activación)', 'Otras', 'Servicio de fondo de la promoción de Netflix.'),
  AppPreinstalada('com.netflix.mediaclient', 'Netflix', 'Otras', 'La app de Netflix preinstalada.', nota: 'Si usas Netflix, no la quites.'),
  AppPreinstalada('com.amazon.mShop.android.shopping', 'Amazon Shopping', 'Otras', 'Tienda de Amazon preinstalada.'),
  AppPreinstalada('com.amazon.appmanager', 'Amazon App Manager', 'Otras', 'Instala y actualiza apps de Amazon en segundo plano.'),
  AppPreinstalada('com.spotify.music', 'Spotify', 'Otras', 'Spotify preinstalado.', nota: 'Si usas Spotify, no lo quites.'),
  AppPreinstalada('com.booking', 'Booking.com', 'Otras', 'Reservas de viaje preinstaladas.'),
  AppPreinstalada('com.zhiliaoapp.musically', 'TikTok', 'Otras', 'TikTok preinstalado.', nota: 'Si usas TikTok, no lo quites.'),
  // Google (opcionales)
  AppPreinstalada('com.google.android.apps.tachyon', 'Google Meet', 'Google', 'Videollamadas de Google.'),
  AppPreinstalada('com.google.android.videos', 'Google TV', 'Google', 'Tienda de películas y series.'),
  AppPreinstalada('com.google.android.apps.youtube.music', 'YouTube Music', 'Google', 'Música de YouTube.'),
  AppPreinstalada('com.google.android.apps.magazines', 'Google Noticias', 'Google', 'Noticias de Google.'),
  AppPreinstalada('com.google.android.apps.podcasts', 'Google Podcasts', 'Google', 'App de podcasts (Google ya la descontinuó).'),
  AppPreinstalada('com.google.android.apps.subscriptions.red', 'Google One', 'Google', 'Suscripción de almacenamiento de Google.',
      nota: 'Si pagas Google One, déjala.'),
  AppPreinstalada('com.google.android.keep', 'Google Keep', 'Google', 'Notas de Google.', nota: 'Si guardas notas en Keep, déjala.'),
  AppPreinstalada('com.google.android.apps.docs', 'Google Drive', 'Google', 'Nube de Google.', nota: 'Si usas Drive, déjala.'),
  // Samsung
  AppPreinstalada('com.samsung.android.bixby.agent', 'Bixby Voice', 'Samsung', 'Asistente de voz de Samsung.',
      nota: 'El botón lateral dejará de abrir Bixby.'),
  AppPreinstalada('com.samsung.android.app.spage', 'Samsung Free', 'Samsung', 'Panel de noticias a la izquierda de la pantalla de inicio.'),
  AppPreinstalada('com.samsung.android.visionintelligence', 'Bixby Vision', 'Samsung', 'Reconocimiento de objetos con la cámara.'),
  AppPreinstalada('com.samsung.android.bixbyvision.framework', 'Bixby Vision (servicio)', 'Samsung', 'Servicio de fondo de Bixby Vision.'),
  AppPreinstalada('com.samsung.android.arzone', 'AR Zone', 'Samsung', 'Efectos de realidad aumentada.'),
  AppPreinstalada('com.samsung.android.aremoji', 'AR Emoji', 'Samsung', 'Emojis con tu cara.'),
  AppPreinstalada('com.samsung.android.app.tips', 'Consejos de Samsung', 'Samsung', 'Notificaciones con trucos del teléfono.'),
  AppPreinstalada('com.samsung.android.tvplus', 'Samsung TV Plus', 'Samsung', 'Canales de TV gratis con anuncios.'),
  AppPreinstalada('com.samsung.android.voc', 'Samsung Members', 'Samsung', 'Comunidad y soporte de Samsung.'),
  AppPreinstalada('com.samsung.android.kidsinstaller', 'Samsung Kids', 'Samsung', 'Modo para niños.'),
  // Xiaomi
  AppPreinstalada('com.miui.analytics', 'MIUI Analytics', 'Xiaomi', 'Envía estadísticas de uso a Xiaomi.'),
  AppPreinstalada('com.miui.msa.global', 'MSA (anuncios)', 'Xiaomi', 'Muestra anuncios en apps del sistema.',
      nota: 'En algunas versiones de MIUI/HyperOS el sistema no deja desactivarla.'),
  AppPreinstalada('com.miui.videoplayer', 'Mi Video', 'Xiaomi', 'Reproductor de video con anuncios.'),
  AppPreinstalada('com.miui.player', 'Mi Music', 'Xiaomi', 'Reproductor de música con anuncios.'),
  AppPreinstalada('com.mi.globalbrowser', 'Mi Browser', 'Xiaomi', 'Navegador de Xiaomi con anuncios.'),
  AppPreinstalada('com.xiaomi.glgm', 'Juegos (Xiaomi)', 'Xiaomi', 'Tienda de juegos de Xiaomi.'),
  AppPreinstalada('com.xiaomi.mipicks', 'GetApps', 'Xiaomi', 'Tienda de apps de Xiaomi.', nota: 'Algunas apps del sistema de Xiaomi se actualizan desde aquí.'),
  AppPreinstalada('com.facemoji.lite.xiaomi', 'Teclado Facemoji', 'Xiaomi', 'Teclado preinstalado.',
      nota: 'Si es tu teclado actual, primero elige otro (por ejemplo Gboard).'),
];

/// "package:com.x.y" por línea (salida de `pm list packages`) → paquetes.
Set<String> leerListaPaquetes(String salida) => {
      for (final l in salida.split('\n'))
        if (l.trim().startsWith('package:')) l.trim().substring(8).trim(),
    };

/// Estado de cada app del catálogo según las tres listas de `pm list packages`. Las que no están
/// en el teléfono no aparecen.
Map<String, EstadoPaquete> estadosCatalogo({
  required Set<String> activas,
  required Set<String> desactivadas,
  required Set<String> todasConQuitadas,
}) {
  final r = <String, EstadoPaquete>{};
  for (final a in appsPreinstaladas) {
    final p = a.paquete;
    if (desactivadas.contains(p)) {
      r[p] = EstadoPaquete.desactivada;
    } else if (activas.contains(p)) {
      r[p] = EstadoPaquete.activa;
    } else if (todasConQuitadas.contains(p)) {
      r[p] = EstadoPaquete.quitada;
    }
  }
  return r;
}
