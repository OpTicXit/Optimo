import 'package:permission_handler/permission_handler.dart';

import '../domain/servicios.dart';

/// Permisos de lectura de medios con permission_handler.
/// Android 13+: READ_MEDIA_IMAGES/VIDEO/AUDIO (Android 14+ puede dar acceso parcial).
/// Android 12 o anterior: READ_EXTERNAL_STORAGE.
class ServicioPermisosReal implements ServicioPermisos {
  ServicioPermisosReal(this._sdk);
  final Future<int> Function() _sdk;

  Future<List<Permission>> _permisos() async =>
      await _sdk() >= 33 ? [Permission.photos, Permission.videos, Permission.audio] : [Permission.storage];

  EstadoPermiso _combinar(List<PermissionStatus> s) {
    // Fotos y videos son los que importan (el audio es opcional).
    final clave = s.length > 1 ? s.sublist(0, 2) : s;
    if (clave.every((x) => x.isGranted)) return EstadoPermiso.concedido;
    if (clave.any((x) => x.isLimited || x.isGranted)) return EstadoPermiso.parcial;
    if (clave.any((x) => x.isPermanentlyDenied)) return EstadoPermiso.bloqueado;
    return EstadoPermiso.denegado;
  }

  @override
  Future<EstadoPermiso> estadoMedios() async {
    final p = await _permisos();
    return _combinar([for (final x in p) await x.status]);
  }

  @override
  Future<EstadoPermiso> pedirMedios() async {
    final p = await _permisos();
    final r = await p.request();
    return _combinar([for (final x in p) r[x] ?? PermissionStatus.denied]);
  }

  @override
  Future<void> abrirAjustesApp() => openAppSettings();
}
