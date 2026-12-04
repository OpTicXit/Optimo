import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../comun/logo.dart';
import '../providers.dart';

class _Paso {
  const _Paso(this.icono, this.titulo, this.texto);
  final IconData icono;
  final String titulo, texto;
}

const _pasos = [
  _Paso(Icons.cleaning_services_outlined, 'Libera espacio de verdad',
      'Encuentra archivos grandes, fotos duplicadas, capturas y videos antiguos. Tú decides qué borrar.'),
  _Paso(Icons.verified_outlined, 'Sin trucos',
      'Nada de "acelerar la RAM", "enfriar la CPU" ni alertas de virus. Solo datos reales de tu teléfono.'),
  _Paso(Icons.wifi_off, 'Privado y sin internet',
      'Optimo no tiene acceso a internet, cuentas ni anuncios. Todo se analiza en tu teléfono.'),
];

class IntroPage extends ConsumerStatefulWidget {
  const IntroPage({super.key});

  @override
  ConsumerState<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends ConsumerState<IntroPage> {
  final _c = PageController();
  int _i = 0;

  bool _guiado = true;

  void _fin() => ref.read(ajustesProvider.notifier).cambiar((a) => a.copyWith(introVista: true, modoGuiado: _guiado));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final ultima = _i == _pasos.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Align(alignment: Alignment.centerRight, child: TextButton(onPressed: _fin, child: const Text('Saltar'))),
          Expanded(
            child: PageView.builder(
              controller: _c,
              itemCount: _pasos.length,
              onPageChanged: (i) => setState(() => _i = i),
              itemBuilder: (_, i) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (i == 0)
                    const LogoOptimo(tamano: 150)
                  else
                    Container(
                      width: 150,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: t.colorScheme.primaryContainer,
                        border: Border.all(color: t.colorScheme.primary.withValues(alpha: 0.5), width: 2),
                      ),
                      child: Icon(_pasos[i].icono, size: 72, color: t.colorScheme.primary),
                    ),
                  const SizedBox(height: 36),
                  Text(_pasos[i].titulo,
                      textAlign: TextAlign.center,
                      style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 14),
                  Text(_pasos[i].texto,
                      textAlign: TextAlign.center,
                      style: t.textTheme.bodyLarge?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  if (i == _pasos.length - 1) ...[
                    const SizedBox(height: 24),
                    Card(
                      child: SwitchListTile(
                        value: _guiado,
                        onChanged: (v) => setState(() => _guiado = v),
                        title: const Text('Modo guiado'),
                        subtitle: const Text('Un asistente paso a paso y consejos en cada pantalla. Puedes cambiarlo en Ajustes.'),
                      ),
                    ),
                  ],
                ]),
              ),
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < _pasos.length; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.all(4),
                width: i == _i ? 24 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: i == _i ? t.colorScheme.secondary : t.colorScheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: ultima
                    ? _fin
                    : () => _c.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic),
                child: Text(ultima ? 'Empezar' : 'Siguiente'),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
