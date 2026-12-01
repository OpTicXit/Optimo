/// Formatos en español para tamaños, duraciones y fechas.
library;

const _unidades = ['B', 'KB', 'MB', 'GB', 'TB'];

/// 1536 -> "1,5 KB". Usa base 1024 y coma decimal, como el administrador de archivos de Android.
String fmtBytes(num bytes, {int decimales = 1}) {
  if (bytes < 0) bytes = 0;
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < _unidades.length - 1) {
    v /= 1024;
    i++;
  }
  final d = i == 0 ? 0 : (v >= 100 ? 0 : decimales);
  return '${v.toStringAsFixed(d).replaceAll('.', ',')} ${_unidades[i]}';
}

/// Milisegundos -> "2 h 15 min", "45 min", "menos de 1 min".
String fmtDuracion(int ms) {
  final min = ms ~/ 60000;
  if (min < 1) return 'menos de 1 min';
  final h = min ~/ 60, m = min % 60;
  if (h == 0) return '$m min';
  return m == 0 ? '$h h' : '$h h $m min';
}

const mesesEs = [
  'enero', 'febrero', 'marzo', 'abril', 'mayo', 'junio',
  'julio', 'agosto', 'septiembre', 'octubre', 'noviembre', 'diciembre',
];

/// "noviembre de 2026"
String fmtMes(int anio, int mes) => '${mesesEs[mes - 1]} de $anio';

/// "3 nov. 2026"
String fmtFecha(DateTime f) => '${f.day} ${mesesEs[f.month - 1].substring(0, 3)}. ${f.year}';

/// Porcentaje entero: 0.734 -> "73 %".
String fmtPct(double x) => '${(x * 100).round()} %';
