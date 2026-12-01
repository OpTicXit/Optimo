/// Hash perceptual por diferencias (dHash) de 64 bits.
///
/// Se reduce la imagen a 9 x 8 en escala de grises y, por cada fila, se compara
/// cada píxel con el de su derecha: 8 comparaciones x 8 filas = 64 bits.
/// Dos fotos parecidas (redimensionadas, recomprimidas, con pequeños cambios)
/// dan hashes con pocos bits distintos (distancia de Hamming baja).
///
/// Se guarda en dos mitades de 32 bits para que funcione igual en todas las
/// plataformas de Dart.
library;

class Huella64 {
  const Huella64(this.alta, this.baja);
  final int alta; // bits 63..32
  final int baja; // bits 31..0

  int distancia(Huella64 o) => _popcount(alta ^ o.alta) + _popcount(baja ^ o.baja);

  String get hex =>
      alta.toRadixString(16).padLeft(8, '0') + baja.toRadixString(16).padLeft(8, '0');

  @override
  bool operator ==(Object other) => other is Huella64 && other.alta == alta && other.baja == baja;
  @override
  int get hashCode => Object.hash(alta, baja);
  @override
  String toString() => hex;
}

int _popcount(int x) {
  x &= 0xFFFFFFFF;
  var c = 0;
  while (x != 0) {
    x &= x - 1;
    c++;
  }
  return c;
}

const anchoDHash = 9, altoDHash = 8;

/// `grises`: 72 valores (0-255) en orden de filas, de una imagen de 9 x 8.
Huella64 dHash(List<int> grises) {
  if (grises.length != anchoDHash * altoDHash) {
    throw ArgumentError('dHash espera ${anchoDHash * altoDHash} píxeles, recibió ${grises.length}');
  }
  var alta = 0, baja = 0, bit = 0;
  for (var y = 0; y < altoDHash; y++) {
    for (var x = 0; x < anchoDHash - 1; x++) {
      final i = y * anchoDHash + x;
      final uno = grises[i] > grises[i + 1];
      if (bit < 32) {
        alta = (alta << 1) | (uno ? 1 : 0);
      } else {
        baja = (baja << 1) | (uno ? 1 : 0);
      }
      bit++;
    }
  }
  return Huella64(alta & 0xFFFFFFFF, baja & 0xFFFFFFFF);
}
