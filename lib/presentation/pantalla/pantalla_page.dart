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
              _Prueba(Icons.grid_on, 'Prueba táctil', 'Si alguna zona no responde',
                  () => ir(const PruebaTactilPage())),
              _Prueba(Icons.ads_click, 'Precisión del toque', 'A cuántos milímetros cae cada toque',
                  () => ir(PruebaPrecisionPage(xdpi: info.value?.xdpi))),
              _Prueba(Icons.touch_app_outlined, 'Multitáctil', 'Cuántos dedos detecta a la vez',
                  () => ir(const PruebaMultitactilPage())),
              _Prueba(Icons.palette_outlined, 'Píxeles y manchas', 'Píxeles muertos, manchas o pantalla quemada',
                  () => ir(const PruebaColoresPage())),
              _Prueba(Icons.speed, 'Frecuencia real', 'Cuántos Hz muestra de verdad',
                  () => ir(PruebaFrecuenciaPage(declaradaHz: info.value?.refrescoMaxHz))),
            ]),
          ),
          const SizedBox(height: 12),
          const _Calibracion(),
          const SizedBox(height: 12),
          const _Arreglos(),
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
        if (diagonal != null) Dato('Tamaño', '${diagonal.toStringAsFixed(1).replaceAll('.', ',')}"'),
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
        subtitle: Text(texto, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        trailing: const Icon(Icons.chevron_right),
        onTap: alTocar,
      );
}

/// Calibración: lo que sí se puede ajustar. Las pantallas capacitivas no se "calibran" como las
/// antiguas; Android no lo permite y ninguna app puede hacerlo.
class _Calibracion extends ConsumerWidget {
  const _Calibracion();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final valores = ref.watch(valoresSistemaProvider).value;
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final opciones = [for (final o in opcionesDesarrollador) if (o.categoria == CategoriaDev.pantalla) o];
    return Tarjeta(
      titulo: 'Calibración',
      icono: Icons.tune,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('El táctil de los teléfonos actuales viene calibrado de fábrica y ninguna app puede recalibrarlo. Lo que sí puedes ajustar:',
            style: secundario),
        for (final (titulo, texto) in calibracionPantalla)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(texto, style: secundario),
            ]),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => ref.read(servicioRevisionProvider).abrirAjuste(AjusteSistema.pantalla),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: const Text('Abrir ajustes de pantalla'),
          ),
        ),
        const Divider(height: 20),
        const Text('Tiempo para mantener presionado', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 2),
        Text('Si abre menús cuando solo querías tocar, ponlo en medio o largo.', style: secundario),
        const SizedBox(height: 8),
        if (valores == null)
          Text('Con Shizuku lo cambias aquí; si no, está en Ajustes › Accesibilidad.', style: secundario)
        else
          _RetrasoPresionar(valores[ClaveDev.retrasoPresionar]),
        const SizedBox(height: 8),
        for (final o in opciones) FilaOpcionDev(o),
      ]),
    );
  }
}

class _Arreglos extends StatelessWidget {
  const _Arreglos();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final secundario = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    Widget lista(List<(String, String)> items, {bool numerada = false}) => Column(children: [
          for (final (i, (titulo, texto)) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (numerada)
                  CircleAvatar(radius: 11, child: Text('${i + 1}', style: t.textTheme.labelSmall))
                else
                  Icon(Icons.check, size: 18, color: t.colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text(texto, style: secundario),
                  ]),
                ),
              ]),
            ),
        ]);
    Widget plegable(String titulo, IconData icono, Widget hijo) => Theme(
          data: t.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            leading: Icon(icono, color: t.colorScheme.primary),
            title: Text(titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
            children: [hijo],
          ),
        );
    return Tarjeta(
      titulo: 'Arreglos',
      icono: Icons.build_outlined,
      child: Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.auto_fix_high, color: t.colorScheme.primary),
          title: const Text('Píxeles atascados', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Destellos de color para intentar destrabarlos'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const ReparadorPixelesPage())),
        ),
        plegable('Si el toque falla', Icons.touch_app_outlined, lista(arreglosToque, numerada: true)),
        plegable('Evitar pantalla quemada (OLED)', Icons.contrast, lista(consejosQuemado)),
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
