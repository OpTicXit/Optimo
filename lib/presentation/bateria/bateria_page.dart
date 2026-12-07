import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/entidades.dart';
import '../../domain/logica/bateria_salud.dart';
import '../../domain/logica/desarrollador.dart';
import '../../domain/servicios.dart';
import '../comun/tarjeta.dart';
import '../desarrollador/desarrollador_page.dart';
import '../guiado/consejo.dart';
import '../providers.dart';
import '../sistema/sistema_page.dart';
import 'historial_bateria_page.dart';
import 'mantenimiento_bateria_page.dart';

/// Batería: estado medido en vivo, salud estimada, consejos y ajustes que ahorran de verdad.
class BateriaPage extends ConsumerStatefulWidget {
  const BateriaPage({super.key, this.intervalo = const Duration(seconds: 3)});
  final Duration intervalo;

  @override
  ConsumerState<BateriaPage> createState() => _BateriaPageState();
}

class _BateriaPageState extends ConsumerState<BateriaPage> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.intervalo, (_) => ref.invalidate(detalleBateriaProvider));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = ref.watch(detalleBateriaProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Batería')),
      body: switch (d) {
        AsyncValue(:final value?) => _Contenido(value),
        AsyncError() => const Center(child: Text('No se pudo leer la batería.')),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

String _estado(Bateria b) => switch (b.estado) {
      EstadoCarga.cargando => switch (b.conectado) {
          'ac' => 'Cargando con cargador',
          'usb' => 'Cargando por USB',
          'inalambrico' => 'Cargando sin cables',
          _ => 'Cargando',
        },
      EstadoCarga.completa => 'Carga completa',
      EstadoCarga.sinCargar => 'Conectado, sin cargar',
      EstadoCarga.descargando => 'Usando la batería',
      EstadoCarga.desconocido => 'Estado desconocido',
    };

String _salud(SaludBateria s) => switch (s) {
      SaludBateria.buena => 'Buena',
      SaludBateria.sobrecalentada => 'Sobrecalentada',
      SaludBateria.muerta => 'Agotada',
      SaludBateria.sobrevoltaje => 'Sobrevoltaje',
      SaludBateria.fallo => 'Falla',
      SaludBateria.fria => 'Fría',
      SaludBateria.desconocida => 'Sin dato',
    };

class _Contenido extends StatelessWidget {
  const _Contenido(this.d);
  final DetalleBateria d;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final b = d.bateria;
    final consejos = consejosBateria(d);
    final colorNivel = b.nivel <= 15 ? Paleta.coral : (b.nivel <= 30 ? Paleta.ambar : Paleta.menta);
    final colorTemp = b.temperaturaC >= 42 ? Paleta.coral : (b.temperaturaC >= 37 ? Paleta.ambar : Paleta.menta);
    final desgaste = d.desgaste;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        const ConsejoGuiado('Estos datos los mide Android y se actualizan solos mientras tienes esta pantalla abierta.'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(children: [
              SizedBox(
                width: 96,
                height: 96,
                child: Stack(fit: StackFit.expand, children: [
                  CircularProgressIndicator(
                    value: b.nivel / 100,
                    strokeWidth: 8,
                    strokeCap: StrokeCap.round,
                    color: colorNivel,
                    backgroundColor: t.colorScheme.surfaceContainerHighest,
                  ),
                  Center(child: Text('${b.nivel} %', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800))),
                ]),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_estado(b), style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  if (d.corrienteMa != null) ...[
                    const SizedBox(height: 4),
                    Text('${b.cargando ? 'Entrando' : 'Consumo'}: ≈ ${d.corrienteMa} mA', style: t.textTheme.bodyMedium),
                  ],
                  const SizedBox(height: 4),
                  Text('${b.temperaturaC.toStringAsFixed(1).replaceAll('.', ',')} °C',
                      style: t.textTheme.bodyMedium?.copyWith(color: colorTemp, fontWeight: FontWeight.w700)),
                ]),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        for (final c in consejos) _Aviso(c),
        Tarjeta(
          titulo: 'Salud de la batería',
          icono: Icons.health_and_safety_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Dato('Estado', _salud(b.salud)),
            if (d.capacidadDisenoMah != null) Dato('De fábrica', '${d.capacidadDisenoMah} mAh'),
            if (d.capacidadEstimadaMah != null) Dato('Actual (estimada)', '≈ ${d.capacidadEstimadaMah} mAh'),
            if (desgaste != null) Dato('Desgaste', '${(desgaste * 100).round()} %'),
            if (b.ciclos != null) Dato('Ciclos de carga', '${b.ciclos}'),
            if (b.voltajeMv != null && b.voltajeMv! > 0) Dato('Voltaje', '${(b.voltajeMv! / 1000).toStringAsFixed(2).replaceAll('.', ',')} V'),
            if (b.tecnologia != null && b.tecnologia!.isNotEmpty) Dato('Tecnología', b.tecnologia!),
            const SizedBox(height: 8),
            Text(
              desgaste == null
                  ? 'Tu teléfono no informa lo necesario para estimar el desgaste con confianza, así que no lo mostramos.'
                  : 'El desgaste es una estimación con el contador de carga del teléfono: es más precisa con la batería sobre 50 % '
                      'y puede variar unos puntos entre lecturas.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        const _AFondo(),
        const SizedBox(height: 12),
        const _AjustesAhorro(),
        const SizedBox(height: 12),
        const _Habitos(),
      ],
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.c);
  final ConsejoBateria c;

  @override
  Widget build(BuildContext context) {
    final color = switch (c.nivel) {
      NivelAviso.alerta => Paleta.coral,
      NivelAviso.atencion => Paleta.ambar,
      NivelAviso.bien => Paleta.menta,
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(c.nivel == NivelAviso.bien ? Icons.check_circle_outline : Icons.warning_amber_rounded, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(c.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(c.texto),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Ajustes que ahorran batería de verdad (con Shizuku) y el perfil de ahorro.
class _AFondo extends StatelessWidget {
  const _AFondo();

  @override
  Widget build(BuildContext context) {
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    final color = Theme.of(context).colorScheme.primary;
    return Tarjeta(
      titulo: 'Mantenimiento a fondo',
      icono: Icons.build_outlined,
      child: Column(children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.checklist, color: color),
          title: const Text('Revisión paso a paso', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Temperatura, apps que gastan, protección de carga y recalibrar el %'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ir(const MantenimientoBateriaPage()),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.bolt, color: color),
          title: const Text('Medir carga y consumo', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Si el cargador y el cable cargan bien, y cuánto dura'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ir(const MedicionBateriaPage()),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.timeline, color: color),
          title: const Text('Historial', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('Cuánto gasta por hora, cuánto dura una carga y si se calienta'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => ir(const HistorialBateriaPage()),
        ),
      ]),
    );
  }
}

class _AjustesAhorro extends ConsumerWidget {
  const _AjustesAhorro();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const ids = ['bateriaAdaptable', 'ahorro', 'datosSiempre', 'limitarWifi'];
    final opciones = [for (final id in ids) opcionesDesarrollador.firstWhere((o) => o.id == id)];
    final permitido = ref.watch(shizukuProvider).value?.permitido ?? false;
    final t = Theme.of(context);
    return Tarjeta(
      titulo: 'Ajustes que ahorran batería',
      icono: Icons.eco_outlined,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (!permitido)
          Text('Con Shizuku puedes cambiarlos aquí mismo. Sin Shizuku, búscalos en Ajustes › Batería.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        for (final o in opciones) FilaOpcionDev(o),
        const SizedBox(height: 12),
        Text('Lo que más ahorra: pantalla a 60 Hz y menos brillo. El perfil "Ahorro de batería" lo hace por ti.',
            style: t.textTheme.bodySmall),
        Wrap(spacing: 8, children: [
          TextButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SistemaPage())),
            icon: const Icon(Icons.battery_saver),
            label: const Text('Perfil de ahorro'),
          ),
          TextButton.icon(
            onPressed: () => Navigator.push(
                context, MaterialPageRoute<void>(builder: (_) => const DesarrolladorPage(categoria: CategoriaDev.bateria))),
            icon: const Icon(Icons.developer_mode),
            label: const Text('Más opciones'),
          ),
        ]),
      ]),
    );
  }
}

class _Habitos extends ConsumerWidget {
  const _Habitos();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return Tarjeta(
      titulo: 'Mantenimiento de la batería',
      icono: Icons.battery_charging_full,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (titulo, texto) in habitosBateria)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.check, size: 18, color: t.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(texto, style: t.textTheme.bodySmall),
                ]),
              ),
            ]),
          ),
        FilledButton.tonalIcon(
          onPressed: () => ref.read(servicioRevisionProvider).abrirAjuste(AjusteSistema.usoBateria),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Abrir ajustes de batería'),
        ),
        const SizedBox(height: 4),
        Text('Ahí está el uso por app y, según la marca, "Carga optimizada", "Proteger batería" o "Carga adaptable".',
            style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
  }
}
