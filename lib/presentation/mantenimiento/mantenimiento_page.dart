import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/formato.dart';
import '../../core/tema.dart';
import '../../domain/logica/mantenimiento.dart';
import '../../domain/logica/revision.dart';
import '../apps/cache_page.dart';
import '../comun/tarjeta.dart';
import '../limpiar/duplicados_page.dart';
import '../limpiar/grandes_page.dart';
import '../limpiar/meses_page.dart';
import '../revision/revision_page.dart';
import '../guiado/consejo.dart';
import 'mantenimiento_notifier.dart';

/// Mantenimiento completo: analiza el teléfono, aplica lo recomendado y muestra el antes y el después.
class MantenimientoPage extends ConsumerWidget {
  const MantenimientoPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(mantenimientoProvider);
    return PopScope(
      canPop: s is! MantAplicando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Mantenimiento completo')),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: switch (s) {
            MantInicio() => const _Inicio(key: ValueKey('inicio')),
            MantAnalizando(:final hechas) => _Analizando(hechas, key: const ValueKey('analizando')),
            MantPlan(:final analisis) => _Plan(analisis, key: const ValueKey('plan')),
            MantAplicando() => _Aplicando(s, key: const ValueKey('aplicando')),
            MantInforme() => _InformeVista(s, key: const ValueKey('informe')),
          },
        ),
      ),
    );
  }
}

class _Inicio extends ConsumerWidget {
  const _Inicio({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const ConsejoGuiado('Tranquilo: Optimo no cambia nada sin preguntarte. Primero analiza y luego tú eliges qué aplicar.'),
        Icon(Icons.build_circle_outlined, size: 80, color: t.colorScheme.primary),
        const SizedBox(height: 16),
        Text('Revisa todo y aplica lo recomendado', textAlign: TextAlign.center, style: t.textTheme.titleLarge),
        const SizedBox(height: 16),
        const Text(
          '1. Analiza el hardware, la batería, el almacenamiento, el sistema, las apps y los archivos.\n'
          '2. Te propone un plan: tú eliges qué aplicar.\n'
          '3. Aplica los ajustes y mide el antes y el después.\n\n'
          'Lo que Android no permite (tocar archivos del sistema o cambiar el procesador) no lo hace ninguna app sin root; '
          'Optimo aplica solo lo que tiene efecto real.',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => ref.read(mantenimientoProvider.notifier).analizar(),
          icon: const Icon(Icons.play_arrow),
          label: const Text('Iniciar análisis completo'),
        ),
      ],
    );
  }
}

class _Analizando extends StatelessWidget {
  const _Analizando(this.hechas, {super.key});
  final Set<EtapaAnalisis> hechas;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        LinearProgressIndicator(value: hechas.length / EtapaAnalisis.values.length, minHeight: 8,
            borderRadius: BorderRadius.circular(8)),
        const SizedBox(height: 24),
        for (final e in EtapaAnalisis.values)
          ListTile(
            leading: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: hechas.contains(e)
                  ? const Icon(Icons.check_circle, color: Paleta.menta, key: ValueKey('ok'))
                  : const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3)),
            ),
            title: Text(nombresEtapa[e]!),
          ),
      ],
    );
  }
}

class _Plan extends ConsumerStatefulWidget {
  const _Plan(this.a, {super.key});
  final Analisis a;

  @override
  ConsumerState<_Plan> createState() => _PlanState();
}

class _PlanState extends ConsumerState<_Plan> {
  late final Set<PasoMantenimiento> _sel = {
    for (final p in widget.a.plan) if (p.recomendado && p.disponible) p.paso,
  };

  @override
  Widget build(BuildContext context) {
    final a = widget.a;
    final t = Theme.of(context);
    final h = a.hardware;
    final pendientes = a.revision.pendientes;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Tarjeta(
          titulo: 'Resultado del análisis',
          icono: Icons.fact_check_outlined,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text('${a.revision.puntuacion}',
                  style: t.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w800, color: colorPuntuacion(a.revision.puntuacion))),
              Text(' / 100', style: t.textTheme.titleMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ]),
            const SizedBox(height: 2),
            Text(
              [
                pendientes.length == 1 ? '1 recomendación' : '${pendientes.length} recomendaciones',
                '${a.revision.enOrden.length} en orden',
              ].join(' · '),
              style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
            const Divider(height: 28),
            if (a.memoria != null) Dato('RAM libre', '${fmtBytes(a.memoria!.disponible)} de ${fmtBytes(a.memoria!.total)}'),
            Dato('Espacio libre', '${fmtBytes(a.almacenamiento.libre)} de ${fmtBytes(a.almacenamiento.total)}'),
            if (a.bateria != null && a.bateria!.nivel >= 0)
              Dato('Batería', '${a.bateria!.nivel} % · ${a.bateria!.temperaturaC.toStringAsFixed(1).replaceAll('.', ',')} °C'),
            Dato('Caché de apps', fmtBytes(a.cacheTotal)),
            Theme(
              data: t.copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                title: Text('Más detalles del teléfono', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.primary)),
                children: [
                  if (h != null) ...[
                    if (h.chip.isNotEmpty) Dato('Procesador', h.chip),
                    Dato('Núcleos', [
                      '${h.nucleos}',
                      if (h.frecuenciaMaxMhz != null) 'hasta ${(h.frecuenciaMaxMhz! / 1000).toStringAsFixed(2).replaceAll('.', ',')} GHz',
                    ].join(' · ')),
                    if (h.refrescoHz > 0) Dato('Pantalla', '${a.info?.pantalla ?? ''} · ${h.refrescoHz.round()} Hz'),
                  ],
                  if (a.info != null) Dato('Android', '${a.info!.android} (API ${a.info!.sdk})'),
                  if (a.bateria?.ciclos != null) Dato('Ciclos de batería', '${a.bateria!.ciclos}'),
                  if (h != null) ...[
                    Dato('Sensores', '${h.sensores.length}'),
                    if (h.kernel.isNotEmpty) Dato('Kernel', h.kernel.split('-').first),
                  ],
                  if (a.archivosGrandes != null) Dato('Archivos grandes', '${a.archivosGrandes} · ${fmtBytes(a.bytesGrandes)}'),
                  if (a.capturas != null) Dato('Capturas de pantalla', '${a.capturas}'),
                ],
              ),
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Text('Ajustes que Optimo puede aplicar', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 4),
        for (final p in a.plan)
          Card(
            margin: const EdgeInsets.only(top: 8),
            child: CheckboxListTile(
              value: _sel.contains(p.paso),
              onChanged: p.disponible ? (v) => setState(() => v == true ? _sel.add(p.paso) : _sel.remove(p.paso)) : null,
              title: Text(p.titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(p.disponible ? p.detalle : '${p.detalle}\n${p.motivoNoDisponible}',
                    style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              ),
            ),
          ),
        if (!a.shizuku.permitido) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CachePage())),
            icon: const Icon(Icons.extension_outlined),
            label: const Text('Configurar Shizuku para activar más ajustes'),
          ),
        ],
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _sel.isEmpty ? null : () => ref.read(mantenimientoProvider.notifier).aplicar(_sel),
          icon: const Icon(Icons.auto_fix_high),
          label: Text(_sel.isEmpty ? 'Elige al menos un ajuste' : 'Aplicar ${_sel.length} ${_sel.length == 1 ? 'ajuste' : 'ajustes'}'),
        ),
        const SizedBox(height: 24),
        _Manuales(a),
      ],
    );
  }
}

/// Lo que necesita una decisión del usuario (no se aplica solo).
class _Manuales extends StatelessWidget {
  const _Manuales(this.a);
  final Analisis a;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    void ir(Widget w) => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => w));
    final items = <(IconData, String, VoidCallback)>[
      if (a.revision.pendientes.any((h) => h.id == 'sinUso'))
        (Icons.apps_outage, 'Revisar ${a.revision.hallazgos.firstWhere((h) => h.id == 'sinUso').apps.length} apps sin usar', () => ir(const RevisionPage())),
      if ((a.archivosGrandes ?? 0) > 0) (Icons.file_present_outlined, 'Revisar ${a.archivosGrandes} archivos grandes', () => ir(const GrandesPage())),
      if ((a.capturas ?? 0) > 0) (Icons.screenshot_outlined, 'Revisar ${a.capturas} capturas de pantalla', () => ir(const MesesPage.capturas())),
      (Icons.collections_outlined, 'Buscar fotos duplicadas', () => ir(const DuplicadosPage())),
      for (final h in a.revision.pendientes)
        if (const {'parche', 'reinicio', 'temperatura', 'ahorro', 'fondo'}.contains(h.id))
          (h.gravedad == Gravedad.importante ? Icons.error_outline : Icons.tips_and_updates_outlined, h.titulo, () => ir(const RevisionPage())),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Para revisar tú', style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      Text('Necesitan tu decisión, así que Optimo no los hace solo.', style: t.textTheme.bodySmall),
      for (final (icono, texto, accion) in items)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(icono),
          title: Text(texto),
          trailing: const Icon(Icons.chevron_right),
          onTap: accion,
        ),
    ]);
  }
}

const _nombresPaso = {
  PasoMantenimiento.borrarCaches: 'Borrar la caché de todas las apps',
  PasoMantenimiento.animaciones: 'Animaciones a 0,5x',
  PasoMantenimiento.optimizarApps: 'Optimizar las apps (ART)',
  PasoMantenimiento.cerrarSegundoPlano: 'Cerrar apps en segundo plano',
};

class _Aplicando extends StatelessWidget {
  const _Aplicando(this.s, {super.key});
  final MantAplicando s;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text(s.actual == null ? 'Midiendo el resultado…' : 'Aplicando ajustes', style: t.textTheme.titleLarge),
        const SizedBox(height: 4),
        const Text('No cierres Optimo. Optimizar las apps puede tardar varios minutos.'),
        const SizedBox(height: 16),
        for (final p in s.pasos)
          () {
            final r = s.hechos.where((h) => h.paso == p).firstOrNull;
            return ListTile(
              leading: r != null
                  ? Icon(r.ok ? Icons.check_circle : Icons.cancel, color: r.ok ? Paleta.menta : Paleta.coral)
                  : p == s.actual
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 3))
                      : Icon(Icons.radio_button_unchecked, color: t.colorScheme.outline),
              title: Text(_nombresPaso[p]!),
              subtitle: r == null ? null : Text(r.ok ? 'Listo en ${r.duracion.inSeconds} s' : 'No se pudo aplicar en este teléfono'),
            );
          }(),
      ],
    );
  }
}

class _InformeVista extends ConsumerWidget {
  const _InformeVista(this.s, {super.key});
  final MantInforme s;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final i = s.informe;
    Widget fila(String etiqueta, String antes, String despues, {String? cambio}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(flex: 3, child: Text(etiqueta)),
            Expanded(flex: 2, child: Text(antes, style: t.textTheme.bodySmall)),
            const Icon(Icons.arrow_forward, size: 14),
            const SizedBox(width: 6),
            Expanded(flex: 2, child: Text(despues, style: const TextStyle(fontWeight: FontWeight.w700))),
            if (cambio != null) Text(cambio, style: const TextStyle(color: Paleta.menta, fontWeight: FontWeight.w700)),
          ]),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Icon(Icons.verified, size: 64, color: Paleta.menta),
        const SizedBox(height: 8),
        Text('Mantenimiento terminado', textAlign: TextAlign.center, style: t.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Tarjeta(
          titulo: 'Antes y después (medido)',
          icono: Icons.compare_arrows,
          child: Column(children: [
            fila('Espacio libre', fmtBytes(i.antes.libre), fmtBytes(i.despues.libre),
                cambio: i.espacioLiberado > 0 ? '+${fmtBytes(i.espacioLiberado)}' : null),
            fila('Caché de apps', fmtBytes(i.antes.cache), fmtBytes(i.despues.cache),
                cambio: i.cacheLiberada > 0 ? '−${fmtBytes(i.cacheLiberada)}' : null),
            fila('RAM disponible', fmtBytes(i.antes.ramDisponible), fmtBytes(i.despues.ramDisponible)),
            fila('Puntuación', '${i.antes.puntuacion}', '${i.despues.puntuacion}',
                cambio: i.cambioPuntuacion > 0 ? '+${i.cambioPuntuacion}' : null),
          ]),
        ),
        const SizedBox(height: 12),
        for (final r in s.resultados)
          ListTile(
            leading: Icon(r.ok ? Icons.check_circle : Icons.cancel, color: r.ok ? Paleta.menta : Paleta.coral),
            title: Text(_nombresPaso[r.paso]!),
            subtitle: Text(r.ok ? 'Aplicado' : 'No se pudo aplicar en este teléfono'),
          ),
        const SizedBox(height: 8),
        Text(
          'La RAM disponible vuelve a ocuparse con el uso normal: es lo esperado en Android. Los cambios que se notan '
          'son el espacio liberado, las animaciones más cortas y las apps optimizadas.',
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
        _Manuales(s.analisis),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () => ref.read(mantenimientoProvider.notifier).reiniciar(), child: const Text('Volver a empezar')),
      ],
    );
  }
}
