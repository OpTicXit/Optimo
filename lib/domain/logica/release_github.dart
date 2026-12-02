import 'novedades.dart';

/// Una versión publicada en GitHub Releases.
class ReleaseGithub {
  const ReleaseGithub({required this.version, required this.notas, required this.urlApk, required this.tamano});
  final String version; // "1.3.0"
  final String notas;
  final String urlApk;
  final int tamano;
}

/// Lee la respuesta de `GET /repos/{dueño}/{repo}/releases/latest` y busca el APK de la
/// variante GitHub (`*-github.apk`). null si no es una versión válida o no trae ese APK.
ReleaseGithub? leerRelease(Map<String, Object?> json) {
  final tag = json['tag_name'] as String?;
  if (tag == null || json['draft'] == true || json['prerelease'] == true) return null;
  final version = tag.startsWith('v') ? tag.substring(1) : tag;
  if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(version)) return null;
  for (final a in (json['assets'] as List<Object?>? ?? const [])) {
    final m = a! as Map<String, Object?>;
    final nombre = m['name'] as String? ?? '';
    if (nombre.endsWith('-github.apk')) {
      return ReleaseGithub(
        version: version,
        notas: (json['body'] as String? ?? '').trim(),
        urlApk: m['browser_download_url']! as String,
        tamano: (m['size'] as num?)?.toInt() ?? 0,
      );
    }
  }
  return null;
}

/// true si la versión publicada es más nueva que la instalada.
bool hayVersionNueva(ReleaseGithub r, String instalada) => compararVersiones(r.version, instalada) > 0;
