import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/logica/desarrollador.dart';
import '../../domain/logica/pantalla.dart';
import '../../domain/logica/perfiles.dart';
import '../../domain/servicios.dart';
import '../comun/tarjeta.dart';
import '../desarrollador/desarrollador_page.dart';
import '../guiado/consejo.dart';
import '../providers.dart';
import '../sistema/ajustes_sistema.dart';
import 'pruebas_pantalla.dart';

String _hz(double v) => v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1);

/// Pantalla: datos, pruebas (píxeles, táctil, multitáctil, frecuencia) y ajustes del toque.
class PantallaPage extends ConsumerWidget {
  const PantallaPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(pantallaProvider);
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    return Scaffold(
      appBar: AppBar(title: const Text('Pantalla')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          const ConsejoGuiado('Haz primero la prueba táctil: en un minuto sabes si alguna zona de la pantalla no responde.'),
          switch (info) {
            AsyncData(:final value) => _Datos(value),
            AsyncError() => const Card(child: ListTile(title: Text('No se pudo leer la pantalla.'))),
            _ => const LinearProgressIndicator(),
          },
          const SizedBox(height: 12),
          Tarjeta(
            titulo: 'Pruebas',
            icono: Icons.fact_check_outlined,
            child: Column(children: [
              _Prueba(Icons.grid_on, 'Prueba táctil', 'Pasa el dedo por toda la pantalla y ve si alguna zona no responde.',
                  () => ir(const PruebaTactilPage())),
              _Prueba(Icons.touch_app_outlined, 'Multitáctil', 'Cuántos dedos detecta a la vez y si alguno se pierde.',
                  () => ir(const PruebaMultitactilPage())),
              _Prueba(Icons.palette_outlined, 'Píxeles y manchas', 'Colores sólidos para encontrar píxeles muertos, manchas o pantalla quemada.',
                  () => ir(const PruebaColoresPage())),
              _Prueba(Icons.speed, 'Frecuencia real', 'Cuántos Hz está mostrando de verdad ahora.',
                  () => ir(PruebaFrecuenciaPage(declaradaHz: info.value?.refrescoMaxHz))),
            ]),
          ),
          const SizedBox(height: 12),
          const _AjustesToque(),
          const SizedBox(height: 12),
          const _SiFalla(),
        ],
      ),
    );
  }
}

class _Datos extends StatelessWidget {
  const _Datos(this.p);
  final InfoPantalla p;

  @override
  Widget build(BuildContext context) {
    final diagonal = p.diagonal;
    return Tarjeta(
      titulo: 'Tu pantalla',
      icono: Icons.smartphone,
      child: Column(children: [
        if (diagonal != null) Dato('Tamaño', '${diagonal.toStringAsFixed(1)}"'),
        Dato('Resolución', '${p.anchoPx} × ${p.altoPx}'),
        Dato('Densidad', '${p.densidadDpi} dpi'),
        Dato('Frecuencia ahora', '${_hz(p.refrescoHz)} Hz'),
        if (p.frecuencias.length > 1) Dato('Frecuencias', '${p.frecuencias.map(_hz).join(' · ')} Hz'),
        Dato('HDR', p.hdr.isEmpty ? 'No' : p.hdr.join(', ')),
        Dato('Color amplio', p.colorAmplio ? 'Sí' : 'No'),
        if (p.brilloAuto != null) Dato('Brillo automático', p.brilloAuto! ? 'Activado' : 'Desactivado'),
      ]),
    );
  }
}

class _Prueba extends StatelessWidget {
  const _Prueba(this.icono, this.titulo, this.texto, this.alTocar);
  final IconData icono;
  final String titulo, texto;
  final VoidCallback alTocar;

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icono, color: Theme.of(context).colorScheme.primary),
        title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text(texto),
        trailing: const Icon(Icons.chevron_right),
        onTap: alTocar,
      );
}

/// Ajustes reales del toque. No existe una "calibración" para pantallas capacitivas: lo que sí
/// se puede ajustar es esto.
class _AjustesToque extends ConsumerWidget {
  const _AjustesToque();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final valores = ref.watch(valoresSistemaProvider).value;
    final opciones = [for (final o in opcionesDesarrollador) if (o.categoria == CategoriaDev.pantalla) o];
    return Tarjeta(
      titulo: 'Ajustes del toque',
      icono: Icons.tune,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
          'Las pantallas táctiles actuales no se "calibran": si una zona no responde es un fallo físico. '
          'Lo que sí puedes ajustar:',
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 12),
        const Text('Sensibilidad táctil (modo guantes)', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('Muchos Samsung, Motorola y Xiaomi la traen para usar protector de vidrio. Está en Ajustes › Pantalla.'),
        TextButton.icon(
          onPressed: () => ref.read(servicioRevisionProvider).abrirAjuste(AjusteSistema.pantalla),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Abrir ajustes de pantalla'),
        ),
        const SizedBox(height: 4),
        const Text('Tiempo para mantener presionado', style: TextStyle(fontWeight: FontWeight.w700)),
        const Text('Si el teléfono abre menús cuando solo querías tocar, ponlo en medio o largo. No cambia la sensibilidad.'),
        const SizedBox(height: 8),
        if (valores == null)
          Text('Con Shizuku lo cambias aquí; si no, está en Ajustes › Accesibilidad.', style: t.textTheme.bodySmall)
        else
          _RetrasoPresionar(valores[ClaveDev.retrasoPresionar]),
        const SizedBox(height: 12),
        for (final o in opciones) ...[
          Text(o.nombre, style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(o.recomendacion),
          ControlOpcionDev(o),
          const SizedBox(height: 10),
        ],
        TextButton.icon(
          onPressed: () => Navigator.push(
              context, MaterialPageRoute<void>(builder: (_) => const DesarrolladorPage(categoria: CategoriaDev.pantalla))),
          icon: const Icon(Icons.developer_mode),
          label: const Text('Ver en la guía de opciones de desarrollador'),
        ),
      ]),
    );
  }
}

class _RetrasoPresionar extends ConsumerWidget {
  const _RetrasoPresionar(this.actual);
  final String? actual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = int.tryParse(actual ?? '') ?? 400;
    final sel = v >= 1500 ? '1500' : (v >= 1000 ? '1000' : '400');
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: '400', label: Text('Corto')),
        ButtonSegment(value: '1000', label: Text('Medio')),
        ButtonSegment(value: '1500', label: Text('Largo')),
      ],
      selected: {sel},
      onSelectionChanged: (s) => aplicarCambios(ref, [CambioAjuste(ClaveDev.retrasoPresionar, s.first)]),
    );
  }
}

class _SiFalla extends StatelessWidget {
  const _SiFalla();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Tarjeta(
      titulo: 'Si el toque falla',
      icono: Icons.build_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, (titulo, texto)) in arreglosToque.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 12, child: Text('${i + 1}', style: t.textTheme.labelSmall)),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(texto, style: t.textTheme.bodySmall),
                ]),
              ),
            ]),
          ),
      ]),
    );
  }
}
