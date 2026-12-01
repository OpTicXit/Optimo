import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Espera a que el usuario vuelva a Optimo (después de abrir una pantalla del sistema).
Future<void> esperarRegreso() {
  final c = Completer<void>();
  late final AppLifecycleListener oyente;
  var salio = false;
  oyente = AppLifecycleListener(
    onHide: () => salio = true,
    onPause: () => salio = true,
    onResume: () {
      if (salio && !c.isCompleted) {
        oyente.dispose();
        c.complete();
      }
    },
  );
  return c.future;
}
