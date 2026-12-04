import 'package:material_ui/material_ui.dart';

/// Tarjeta con título e ícono, usada en todas las pantallas.
class Tarjeta extends StatelessWidget {
  const Tarjeta({super.key, required this.titulo, required this.icono, required this.child, this.accion, this.alTocar});
  final String titulo;
  final IconData icono;
  final Widget child;
  final Widget? accion;
  final VoidCallback? alTocar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: alTocar,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: t.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(12)),
                  child: Icon(icono, size: 20, color: t.colorScheme.onPrimaryContainer),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(titulo, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                ?accion,
              ]),
              const SizedBox(height: 14),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Animación de entrada escalonada (aparece y sube un poco).
class Entrada extends StatelessWidget {
  const Entrada({super.key, required this.indice, required this.child});
  final int indice;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 350 + indice * 70),
        curve: Curves.easeOutCubic,
        builder: (_, v, c) => Opacity(opacity: v, child: Transform.translate(offset: Offset(0, 16 * (1 - v)), child: c)),
        child: child,
      );
}

/// Fila "etiqueta → valor". Si el valor no cabe en una línea junto a la etiqueta, se muestra
/// debajo de ella (así no queda partido en una columna angosta a media pantalla).
class Dato extends StatelessWidget {
  const Dato(this.etiqueta, this.valor, {super.key});
  final String etiqueta, valor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final estiloEtiqueta = t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final estiloValor = t.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600);
    final escala = MediaQuery.textScalerOf(context);
    return LayoutBuilder(builder: (context, c) {
      double ancho(String texto, TextStyle? estilo) => (TextPainter(
            text: TextSpan(text: texto, style: estilo),
            textDirection: TextDirection.ltr,
            textScaler: escala,
            maxLines: 1,
          )..layout())
              .width;
      const separacion = 16.0;
      final cabe = ancho(etiqueta, estiloEtiqueta) + separacion + ancho(valor, estiloValor) <= c.maxWidth;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: cabe
            ? Row(children: [
                Text(etiqueta, style: estiloEtiqueta),
                const SizedBox(width: separacion),
                Expanded(child: Text(valor, textAlign: TextAlign.end, style: estiloValor)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(etiqueta, style: estiloEtiqueta),
                const SizedBox(height: 2),
                Text(valor, style: estiloValor),
              ]),
      );
    });
  }
}
