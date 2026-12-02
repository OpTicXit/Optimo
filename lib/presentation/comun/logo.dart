import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';

/// Logo de Optimo (el mismo del ícono). Se decodifica al tamaño en pantalla para no gastar memoria.
class LogoOptimo extends StatelessWidget {
  const LogoOptimo({super.key, this.tamano = 40, this.conFondo = true});
  final double tamano;
  final bool conFondo;

  @override
  Widget build(BuildContext context) {
    final px = (tamano * MediaQuery.devicePixelRatioOf(context)).round();
    final imagen = Image.asset(
      'assets/icono/foreground.png',
      width: tamano,
      height: tamano,
      cacheWidth: px,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Logo de Optimo',
    );
    if (!conFondo) return imagen;
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: Paleta.superficie,
        borderRadius: BorderRadius.circular(tamano * 0.26),
        boxShadow: brilloNeon(context, intensidad: 0.8),
      ),
      child: imagen,
    );
  }
}
