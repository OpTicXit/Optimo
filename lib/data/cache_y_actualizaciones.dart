import 'package:flutter/services.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../domain/entidades.dart';
import '../domain/servicios.dart';
import 'canales.dart';

const canalShizuku = MethodChannel('optimo/shizuku');
const paqueteShizuku = 'moe.shizuku.privileged.api';
const urlShizukuPlay = 'https://play.google.com/store/apps/details?id=$paqueteShizuku';
const urlVersiones = 'https://github.com/OpTicXit/Optimo/releases';

class ServicioCacheShizuku implements ServicioCache {
  @override
  Future<EstadoShizuku> estado() async {
    final m = await canalShizuku.invokeMapMethod<String, bool>('estado') ?? const {};
    return EstadoShizuku(
      instalado: m['instalado'] ?? false,
      activo: m['activo'] ?? false,
      permitido: m['permitido'] ?? false,
    );
  }

  @override
  Future<bool> pedirPermiso() async => await canalShizuku.invokeMethod<bool>('pedirPermiso') ?? false;

  @override
  Future<bool> borrarTodo() async => (await ejecutar(ComandoShizuku.borrarCaches)).ok;

  @override
  Future<ResultadoComando> ejecutar(ComandoShizuku comando) async {
    final m = await canalShizuku.invokeMapMethod<String, Object?>('ejecutar', {'comando': comando.name}) ?? const {};
    return ResultadoComando(
      ok: m['ok'] == true,
      duracion: Duration(milliseconds: (m['ms'] as num?)?.toInt() ?? 0),
    );
  }

  @override
  Future<Map<String, String?>?> leerAjustes(List<String> claves) async {
    final m = await canalShizuku.invokeMapMethod<String, String?>('leerAjustes', {'claves': claves});
    return m;
  }

  @override
  Future<bool> escribirAjuste(String clave, String? valor) async =>
      await canalShizuku.invokeMethod<bool>('escribirAjuste', {'clave': clave, 'valor': valor}) ?? false;

  @override
  Future<bool> modoJuego(String paquete, String modo) async =>
      await canalShizuku.invokeMethod<bool>('modoJuego', {'paquete': paquete, 'modo': modo}) ?? false;

  @override
  Future<void> abrirShizuku({required bool instalado}) async {
    if (instalado && (await canalAcciones.invokeMethod<bool>('abrirApp', {'paquete': paqueteShizuku}) ?? false)) {
      return;
    }
    await launchUrl(Uri.parse(urlShizukuPlay), mode: LaunchMode.externalApplication);
  }
}

/// Actualizaciones: con Google Play usa la actualización dentro de la app (no requiere que Optimo
/// tenga internet: la descarga la hace Play Store). Las versiones de prueba abren Releases.
class ServicioActualizacionesReal implements ServicioActualizaciones {
  @override
  Future<(String, String)> versionActual() async {
    final i = await PackageInfo.fromPlatform();
    return (i.version, i.buildNumber);
  }

  @override
  Future<EstadoActualizacion> buscar() async {
    try {
      final info = await InAppUpdate.checkForUpdate();
      return EstadoActualizacion(
        disponible: info.updateAvailability == UpdateAvailability.updateAvailable,
        desdePlay: true,
        versionDisponible: info.availableVersionCode,
      );
    } on PlatformException {
      // No se instaló desde Google Play (APK de prueba).
      return const EstadoActualizacion(disponible: false, desdePlay: false);
    }
  }

  @override
  Future<bool> actualizar() async {
    try {
      return await InAppUpdate.performImmediateUpdate() == AppUpdateResult.success;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<ResultadoInstalacion> descargarEInstalar(EstadoActualizacion e, {void Function(double)? progreso}) async =>
      ResultadoInstalacion.error; // en Google Play no se instalan APK

  @override
  Future<void> abrirPaginaVersiones() => launchUrl(Uri.parse(urlVersiones), mode: LaunchMode.externalApplication);
}
