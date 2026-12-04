import 'package:material_ui/material_ui.dart';

/// Acentos neón que el usuario puede elegir en Ajustes.
enum AcentoNeon { verde, azul, rosa, morado }

class ColoresNeon {
  const ColoresNeon(this.oscuro, this.claro, this.secundario, this.nombre);

  /// Color principal sobre fondo oscuro (brillante).
  final Color oscuro;

  /// Variante con contraste suficiente sobre fondo claro.
  final Color claro;
  final Color secundario;
  final String nombre;
}

const coloresNeon = {
  AcentoNeon.verde: ColoresNeon(Color(0xFF00F5A0), Color(0xFF00895A), Color(0xFF00E5FF), 'Verde'),
  AcentoNeon.azul: ColoresNeon(Color(0xFF00B8FF), Color(0xFF0068B8), Color(0xFF8B7CFF), 'Azul'),
  AcentoNeon.rosa: ColoresNeon(Color(0xFFFF2BD6), Color(0xFFC0008F), Color(0xFF00E5FF), 'Rosa'),
  AcentoNeon.morado: ColoresNeon(Color(0xFFB26BFF), Color(0xFF7A2FE0), Color(0xFFFF2BD6), 'Morado'),
};

/// Colores de estado (iguales en todos los acentos para que significan siempre lo mismo).
abstract final class Paleta {
  static const menta = Color(0xFF00F5A0); // bien
  static const ambar = Color(0xFFFFB020); // atención
  static const coral = Color(0xFFFF4D6D); // importante
  static const pizarra = Color(0xFF64748B);
  static const fondo = Color(0xFF05070D);
  static const superficie = Color(0xFF0B1020);
  static const superficieAlta = Color(0xFF121A30);
}

ThemeData temaOptimo(Brightness brillo, [AcentoNeon acento = AcentoNeon.verde]) {
  final oscuro = brillo == Brightness.dark;
  final n = coloresNeon[acento]!;
  final primario = oscuro ? n.oscuro : n.claro;
  final base = ColorScheme.fromSeed(seedColor: n.oscuro, brightness: brillo);
  final cs = base.copyWith(
    primary: primario,
    onPrimary: oscuro ? const Color(0xFF02060C) : Colors.white,
    primaryContainer: primario.withValues(alpha: oscuro ? 0.16 : 0.12),
    onPrimaryContainer: oscuro ? n.oscuro : n.claro,
    secondary: n.secundario,
    onSecondary: const Color(0xFF02060C),
    secondaryContainer: n.secundario.withValues(alpha: oscuro ? 0.16 : 0.14),
    onSecondaryContainer: oscuro ? n.secundario : Color.lerp(n.secundario, Colors.black, 0.45),
    tertiary: Paleta.ambar,
    error: oscuro ? const Color(0xFFFF6B85) : const Color(0xFFD92D20),
    surface: oscuro ? Paleta.fondo : const Color(0xFFF4F7FB),
    surfaceContainerLowest: oscuro ? const Color(0xFF03050A) : Colors.white,
    surfaceContainerLow: oscuro ? Paleta.superficie : Colors.white,
    surfaceContainer: oscuro ? const Color(0xFF0E1426) : const Color(0xFFEDF2F8),
    surfaceContainerHigh: oscuro ? Paleta.superficieAlta : const Color(0xFFE4EBF4),
    surfaceContainerHighest: oscuro ? const Color(0xFF1A2440) : const Color(0xFFDAE3EE),
    outlineVariant: oscuro ? Colors.white.withValues(alpha: 0.07) : const Color(0xFFDDE4EE),
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brillo,
    colorScheme: cs,
    scaffoldBackgroundColor: cs.surface,
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: cs.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: cs.outlineVariant),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: cs.surface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: cs.onSurface),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: cs.surfaceContainerLow,
      indicatorColor: cs.primaryContainer,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(color: s.contains(WidgetState.selected) ? cs.primary : cs.onSurfaceVariant),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// Resplandor neón barato (una sola sombra, sin desenfoque de fondo). Solo en modo oscuro.
List<BoxShadow> brilloNeon(BuildContext context, {double intensidad = 1}) {
  final t = Theme.of(context);
  if (t.brightness != Brightness.dark) return const [];
  return [BoxShadow(color: t.colorScheme.primary.withValues(alpha: 0.14 * intensidad), blurRadius: 24, spreadRadius: -4)];
}

/// Color según cuánto se usa algo (0-1).
Color colorUso(double f) => f < 0.75 ? Paleta.menta : (f < 0.9 ? Paleta.ambar : Paleta.coral);
