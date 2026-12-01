import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/tema.dart';
import 'domain/ajustes.dart';
import 'presentation/inicio/inicio_page.dart';
import 'presentation/intro/intro_page.dart';
import 'presentation/providers.dart';

class OptimoApp extends ConsumerWidget {
  const OptimoApp({super.key, this.navigatorKey});
  final GlobalKey<NavigatorState>? navigatorKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(ajustesProvider);
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Optimo',
      debugShowCheckedModeBanner: false,
      theme: temaOptimo(Brightness.light),
      darkTheme: temaOptimo(Brightness.dark),
      themeMode: switch (a.tema) {
        ModoTema.sistema => ThemeMode.system,
        ModoTema.claro => ThemeMode.light,
        ModoTema.oscuro => ThemeMode.dark,
      },
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: a.introVista ? const InicioPage() : const IntroPage(),
    );
  }
}
