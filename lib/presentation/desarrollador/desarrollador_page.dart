import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/desarrollador.dart';
import '../../domain/logica/perfiles.dart';
import '../../domain/servicios.dart';
import '../apps/cache_page.dart';
import '../guiado/consejo.dart';
import '../providers.dart';
import '../sistema/ajustes_sistema.dart';
import '../sistema/sistema_page.dart';

/// Guía de las Opciones de desarrollador: qué conviene cambiar para juegos, red, batería y
/// pantalla, qué depende de tu uso y qué no tocar. Lo que tiene interruptor se cambia con Shizuku.
class DesarrolladorPage extends ConsumerStatefulWidget {
  const DesarrolladorPage({super.key, this.categoria = CategoriaDev.juegos});
  final CategoriaDev categoria;

  @override
  ConsumerState<DesarrolladorPage> createState() => _DesarrolladorPageState();
}

class _DesarrolladorPageState extends ConsumerState<DesarrolladorPage> {
  late CategoriaDev _categoria = widget.categoria;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final lista = [for (final o in opcionesDesarrollador) if (o.categoria == _categoria) o];
    final hayOriginales = ref.watch(ajustesProvider.select((a) => a.originalesSistema != null));
    return Scaffold(
      appBar: AppBar(title: const Text('Opciones de desarrollador')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
        children: [
          Text(
            'Qué vale la pena cambiar y qué no. Lo que tiene interruptor lo cambia Optimo por ti (con Shizuku) y se puede '
            'restaurar; el resto te lo explicamos para que decidas.',
            style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          const ConsejoGuiado('Empieza por las marcadas como "Vale la pena". Si algo empeora, toca "Restaurar valores originales" abajo.'),
          const _AvisoShizuku(),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final c in CategoriaDev.values)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(nombresCategoriaDev[c]!),
                    selected: c == _categoria,
                    onSelected: (_) => setState(() => _categoria = c),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          for (final o in lista) TarjetaOpcionDev(o),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => ref.read(servicioRevisionProvider).abrirAjuste(AjusteSistema.desarrollador),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Abrir las Opciones de desarrollador'),
          ),
          const _ComoActivar(),
          if (hayOriginales) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () async {
                await restaurarTodo(ref);
                if (context.mounted) {
                  ScaffoldMessenger.of(context)
                      .showSnackBar(const SnackBar(content: Text('Se restauraron los valores originales')));
                }
              },
              icon: const Icon(Icons.restore),
              label: const Text('Restaurar valores originales'),
            ),
          ],
        ],
      ),
    );
  }
}

class _AvisoShizuku extends ConsumerWidget {
  const _AvisoShizuku();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final permitido = ref.watch(shizukuProvider).value?.permitido ?? false;
    if (permitido) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.extension_outlined),
          title: const Text('Activa Shizuku para cambiarlas con un toque'),
          subtitle: const Text('Sin Shizuku igual puedes leer la guía y cambiarlas tú en Ajustes.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const CachePage())),
        ),
      ),
    );
  }
}

class _ComoActivar extends StatelessWidget {
  const _ComoActivar();

  @override
  Widget build(BuildContext context) => const ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text('¿No ves las Opciones de desarrollador?'),
        childrenPadding: EdgeInsets.only(bottom: 12),
        expandedAlignment: Alignment.centerLeft,
        children: [
          Text('Ve a Ajustes › Información del teléfono y toca 7 veces "Número de compilación" (en Xiaomi, "Versión de MIUI/HyperOS"). '
              'Después aparecen en Ajustes › Sistema › Opciones de desarrollador.'),
        ],
      );
}

Color colorVeredicto(Veredicto v) => switch (v) {
      Veredicto.vale => Paleta.menta,
      Veredicto.depende => Paleta.ambar,
      Veredicto.noTocar => Paleta.coral,
    };

/// Tarjeta de una opción con su veredicto, explicación y control.
class TarjetaOpcionDev extends StatelessWidget {
  const TarjetaOpcionDev(this.opcion, {super.key});
  final OpcionDev opcion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = colorVeredicto(opcion.veredicto);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: color.withValues(alpha: 0.6)),
            ),
            child: Text(nombresVeredicto[opcion.veredicto]!,
                style: t.textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 10),
          Text(opcion.nombre, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(opcion.queHace),
          const SizedBox(height: 8),
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'Qué hacer: ', style: TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: opcion.recomendacion),
          ])),
          if (opcion.costo != null) ...[
            const SizedBox(height: 6),
            Text('Costo: ${opcion.costo}', style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ],
          ControlOpcionDev(opcion),
        ]),
      ),
    );
  }
}

/// El control de una opción (interruptor, animaciones, refresco o enlace), si lo tiene.
class ControlOpcionDev extends ConsumerStatefulWidget {
  const ControlOpcionDev(this.opcion, {super.key});
  final OpcionDev opcion;

  @override
  ConsumerState<ControlOpcionDev> createState() => _ControlOpcionDevState();
}

class _ControlOpcionDevState extends ConsumerState<ControlOpcionDev> {
  bool _ocupado = false;

  Future<void> _aplicar(List<CambioAjuste> cambios) async {
    setState(() => _ocupado = true);
    final ok = await aplicarCambios(ref, cambios);
    if (!mounted) return;
    setState(() => _ocupado = false);
    if (ok < cambios.length) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tu teléfono no permitió este cambio.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.opcion;
    if (o.tipo == TipoControl.ninguno) return const SizedBox.shrink();
    final t = Theme.of(context);
    final sdk = ref.watch(infoProvider).value?.sdk ?? 99;
    if (sdk < o.minSdk) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text('No está disponible en tu versión de Android.', style: t.textTheme.bodySmall),
      );
    }
    if (o.tipo == TipoControl.enSistema) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SistemaPage())),
          icon: const Icon(Icons.tune),
          label: const Text('Ajustarlo en Ajustes del sistema'),
        ),
      );
    }
    final valores = ref.watch(valoresSistemaProvider).value;
    if (valores == null) return const SizedBox.shrink(); // sin Shizuku: solo la guía
    final Widget control = switch (o.tipo) {
      TipoControl.animaciones => _animaciones(valores),
      TipoControl.refrescoMaximo => _refresco(valores),
      _ => _interruptor(valores),
    };
    return Padding(padding: const EdgeInsets.only(top: 10), child: control);
  }

  Widget _interruptor(Map<String, String?> valores) {
    final o = widget.opcion;
    final encendido = o.encendido(valores);
    final distinto = o.recomendadoEncendido != null && o.recomendadoEncendido != encendido;
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        title: Text(encendido ? 'Activado' : 'Desactivado'),
        subtitle: distinto ? const Text('Está distinto de lo recomendado') : null,
        value: encendido,
        onChanged: _ocupado ? null : (v) => _aplicar([o.cambio(v)]),
      ),
    );
  }

  Widget _animaciones(Map<String, String?> valores) {
    final actual = double.tryParse(valores[ClaveSistema.animador] ?? '1') ?? 1;
    final sel = actual == 0 ? '0' : (actual <= 0.5 ? '0.5' : '1');
    return SegmentedButton<String>(
      showSelectedIcon: false,
      segments: const [
        ButtonSegment(value: '0', label: Text('Sin')),
        ButtonSegment(value: '0.5', label: Text('0,5x')),
        ButtonSegment(value: '1', label: Text('1x')),
      ],
      selected: {sel},
      onSelectionChanged: _ocupado
          ? null
          : (s) => _aplicar([for (final c in ClaveSistema.animaciones) CambioAjuste(c, s.first == '0.5' ? '0.5' : '${s.first}.0')]),
    );
  }

  Widget _refresco(Map<String, String?> valores) {
    final max = ref.watch(pantallaProvider).value?.refrescoMaxHz ?? 60;
    if (max <= 61) return Text('Tu pantalla funciona a 60 Hz: no hay una frecuencia mayor que forzar.', style: Theme.of(context).textTheme.bodySmall);
    final hz = max == max.roundToDouble() ? max.toInt().toString() : max.toStringAsFixed(1);
    final minimo = double.tryParse(valores[ClaveSistema.refrescoMin] ?? '') ?? 0;
    final forzado = minimo >= max - 1;
    final originales = ref.watch(ajustesProvider.select((a) => a.originalesSistema)) ?? const {};
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: SwitchListTile(
        title: Text(forzado ? 'Siempre a $hz Hz' : 'Automático'),
        value: forzado,
        onChanged: _ocupado
            ? null
            : (v) => _aplicar(v
                ? [CambioAjuste(ClaveSistema.refrescoMax, hz), CambioAjuste(ClaveSistema.refrescoMin, hz)]
                : [CambioAjuste(ClaveSistema.refrescoMin, _minimoOriginal(originales[ClaveSistema.refrescoMin], max))]),
      ),
    );
  }
}

/// Si el valor original ya forzaba el máximo, al apagar se deja en automático (sin valor).
String? _minimoOriginal(String? original, double max) {
  final v = double.tryParse(original ?? '');
  return v != null && v >= max - 1 ? null : original;
}
