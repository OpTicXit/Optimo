/// Limpieza de WhatsApp: agrupa sus archivos por tipo, por antigüedad y separa lo que enviaste.
///
/// WhatsApp no guarda a qué chat pertenece cada archivo en un lugar que otras apps puedan leer,
/// así que no se puede separar por chat. Los documentos y los estados tampoco son visibles para
/// otras apps en Android 11+.
library;

import '../entidades.dart';

enum CategoriaWa { imagenes, videos, notasVoz, audios, gifs, stickers, otros }

const nombresWa = {
  CategoriaWa.imagenes: 'Fotos',
  CategoriaWa.videos: 'Videos',
  CategoriaWa.notasVoz: 'Notas de voz',
  CategoriaWa.audios: 'Audios',
  CategoriaWa.gifs: 'GIF',
  CategoriaWa.stickers: 'Stickers',
  CategoriaWa.otros: 'Otros',
};

/// Categoría por la carpeta ("…/WhatsApp/Media/WhatsApp Voice Notes/202449/").
CategoriaWa categoriaWa(String ruta) {
  final r = ruta.toLowerCase();
  if (r.contains('voice notes')) return CategoriaWa.notasVoz;
  if (r.contains('animated gifs')) return CategoriaWa.gifs;
  if (r.contains('stickers')) return CategoriaWa.stickers;
  if (r.contains('images')) return CategoriaWa.imagenes;
  if (r.contains('video')) return CategoriaWa.videos;
  if (r.contains('audio')) return CategoriaWa.audios;
  return CategoriaWa.otros;
}

/// Lo que tú enviaste queda copiado en "Sent": casi siempre ya tienes el original en tu galería.
bool esEnviado(String ruta) => RegExp(r'/sent/?$', caseSensitive: false).hasMatch(ruta);

bool esBusiness(String ruta) => ruta.toLowerCase().contains('whatsapp business');

class ResumenWa {
  const ResumenWa(this.categoria, this.cantidad, this.bytes, this.bytesEnviados);
  final CategoriaWa categoria;
  final int cantidad, bytes, bytesEnviados;
}

/// Totales por categoría, de la que más ocupa a la que menos (sin las vacías).
List<ResumenWa> resumirWa(List<ArchivoMedio> archivos) {
  final cant = <CategoriaWa, int>{}, bytes = <CategoriaWa, int>{}, enviados = <CategoriaWa, int>{};
  for (final a in archivos) {
    final ruta = a.carpeta ?? '';
    final c = categoriaWa(ruta);
    cant[c] = (cant[c] ?? 0) + 1;
    bytes[c] = (bytes[c] ?? 0) + a.tamano;
    if (esEnviado(ruta)) enviados[c] = (enviados[c] ?? 0) + a.tamano;
  }
  return [for (final c in cant.keys) ResumenWa(c, cant[c]!, bytes[c]!, enviados[c] ?? 0)]..sort((a, b) => b.bytes.compareTo(a.bytes));
}

/// Archivos de una categoría, opcionalmente solo los enviados o los anteriores a [antesDe]. Más pesados primero.
List<ArchivoMedio> filtrarWa(List<ArchivoMedio> archivos, CategoriaWa categoria, {bool soloEnviados = false, DateTime? antesDe}) => [
      for (final a in archivos)
        if (categoriaWa(a.carpeta ?? '') == categoria &&
            (!soloEnviados || esEnviado(a.carpeta ?? '')) &&
            (antesDe == null || a.fecha.isBefore(antesDe)))
          a,
    ]..sort((a, b) => b.tamano.compareTo(a.tamano));
