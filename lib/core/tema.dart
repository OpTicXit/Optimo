import 'package:material_ui/material_ui.dart';

/// Paleta "Menta y grafito".
abstract final class Paleta {
  static const teal = Color(0xFF0F766E);
  static const menta = Color(0xFF34D399);
  static const mentaClara = Color(0xFF5EEAD4);
  static const grafito = Color(0xFF0B1220);
  static const grafitoSup = Color(0xFF111A2E);
  static const ambar = Color(0xFFF59E0B);
  static const coral = Color(0xFFF97066);
  static const pizarra = Color(0xFF64748B);
}

ThemeData temaOptimo(Brightness brillo) {
  final oscuro = brillo == Brightness.dark;
  final base = ColorScheme.fromSeed(seedColor: Paleta.teal, brightness: brillo);
  final cs = base.copyWith(
    primary: oscuro ? Paleta.mentaClara : Paleta.teal,
    onPrimary: oscuro ? const Color(0xFF00332E) : Colors.white,
    primaryContainer: oscuro ? const Color(0xFF134E4A) : const Color(0xFFCCFBF1),
    onPrimaryContainer: oscuro ? const Color(0xFFCCFBF1) : const Color(0xFF042F2E),
    secondary: Paleta.menta,
    onSecondary: const Color(0xFF052E1F),
    secondaryContainer: oscuro ? const Color(0xFF14532D) : const Color(0xFFD1FAE5),
    onSecondaryContainer: oscuro ? const Color(0xFFD1FAE5) : const Color(0xFF052E1F),
    tertiary: Paleta.ambar,
    error: oscuro ? const Color(0xFFFDA29B) : const Color(0xFFD92D20),
    surface: oscuro ? Paleta.grafito : const Color(0xFFF6FAF9),
    surfaceContainerLowest: oscuro ? const Color(0xFF070C17) : Colors.white,
    surfaceContainerLow: oscuro ? Paleta.grafitoSup : Colors.white,
    surfaceContainer: oscuro ? const Color(0xFF16213A) : const Color(0xFFEFF5F4),
    surfaceContainerHigh: oscuro ? const Color(0xFF1C2844) : const Color(0xFFE6EFEE),
    surfaceContainerHighest: oscuro ? const Color(0xFF243150) : const Color(0xFFDDE8E6),
    outlineVariant: oscuro ? const Color(0xFF26324D) : const Color(0xFFD5E2E0),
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
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {TargetPlatform.android: FadeForwardsPageTransitionsBuilder()},
    ),
  );
}

/// Color según cuánto se usa algo (0-1): menta, ámbar o coral. Sin rojos alarmistas.
Color colorUso(double f) => f < 0.75 ? Paleta.menta : (f < 0.9 ? Paleta.ambar : Paleta.coral);
