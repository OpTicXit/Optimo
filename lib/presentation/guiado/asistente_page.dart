import 'package:material_ui/material_ui.dart';

import '../../core/tema.dart';
import '../../domain/logica/desarrollador.dart';
import '../apps/cache_page.dart';
import '../bateria/bateria_page.dart';
import '../desarrollador/desarrollador_page.dart';
import '../limpiar/duplicados_page.dart';
import '../limpiar/grandes_page.dart';
import '../limpiar/meses_page.dart';
import '../mantenimiento/mantenimiento_page.dart';
import '../pantalla/pantalla_page.dart';
import '../pantalla/pruebas_pantalla.dart';
import '../rendimiento/apps_rendimiento_page.dart';
import '../rendimiento/benchmark_page.dart';
import '../revision/revision_page.dart';
import '../sistema/sistema_page.dart';
import '../soporte/soporte_page.dart';

/// Un paso de una guía: qué es, por qué sirve y a dónde lleva.
class PasoGuia {
  const PasoGuia(this.titulo, this.explicacion, this.boton, this.destino);
  final String titulo;
  final String explicacion;
  final String boton;
  final Widget Function() destino;
}

class Guia {
  const Guia(this.icono, this.titulo, this.subtitulo, this.pasos);
  final IconData icono;
  final String titulo;
  final String subtitulo;
  final List<PasoGuia> pasos;
}

final guias = [
  Guia(Icons.cleaning_services, 'Liberar espacio', 'Mi teléfono dice que no tiene espacio', [
    PasoGuia('Archivos grandes', 'Primero lo que más pesa: videos largos, descargas olvidadas. Marca lo que no necesites y Android te pide confirmar.',
        'Ver archivos grandes', () => const GrandesPage()),
    PasoGuia('Fotos repetidas', 'Optimo busca copias exactas y fotos casi iguales (ráfagas). Te sugiere cuál conservar con una estrella.',
        'Buscar fotos repetidas', () => const DuplicadosPage()),
    PasoGuia('Capturas de pantalla', 'Las capturas se acumulan sin que te des cuenta. Están agrupadas por mes para revisarlas rápido.',
        'Ver capturas', () => const MesesPage.capturas()),
    PasoGuia('Caché de las apps', 'Son archivos temporales: borrarlos no quita tus datos ni sesiones, y libera espacio al instante.',
        'Borrar caché', () => const CachePage()),
  ]),
  Guia(Icons.speed, 'Que funcione más fluido', 'Siento el teléfono lento', [
    PasoGuia('Mide primero', 'El benchmark mide procesador, memoria y almacenamiento en 15 segundos. Al terminar de optimizar, mide otra vez y compara.',
        'Hacer el benchmark', () => const BenchmarkPage()),
    PasoGuia('Revisión del teléfono', 'Optimo revisa lo que de verdad afecta la fluidez: espacio, temperatura, animaciones y apps olvidadas.',
        'Revisar mi teléfono', () => const RevisionPage()),
    PasoGuia('Mantenimiento completo', 'Analiza todo y aplica lo recomendado (borrar caché, animaciones más cortas, optimizar apps). Al final te muestra el antes y el después.',
        'Hacer mantenimiento', () => const MantenimientoPage()),
    PasoGuia('Quita lo que vino de fábrica', 'Desactiva apps preinstaladas que no usas (Facebook, Bixby, anuncios de Xiaomi…). Es reversible. Necesita Shizuku.',
        'Ver apps preinstaladas', () => const DebloatPage()),
  ]),
  Guia(Icons.battery_charging_full, 'Cuidar la batería', 'La batería me dura poco', [
    PasoGuia('Mira cómo está tu batería', 'Temperatura, consumo en vivo y desgaste estimado. Si algo está mal, te lo dice con un aviso.',
        'Ver mi batería', () => const BateriaPage()),
    PasoGuia('Activa lo que ahorra de verdad', 'Batería adaptable activada, datos móviles que se apagan con Wi-Fi y, si hace falta, el perfil de ahorro.',
        'Ajustes de batería', () => const DesarrolladorPage(categoria: CategoriaDev.bateria)),
    PasoGuia('Cuídala a largo plazo', 'Entre 20 % y 80 %, sin calor y con la protección de carga de tu teléfono. Te mostramos dónde está.',
        'Ver consejos', () => const BateriaPage()),
  ]),
  Guia(Icons.sports_esports_outlined, 'Jugar mejor', 'Quiero más fluidez en los juegos', [
    PasoGuia('Lo que sirve de las opciones de desarrollador', 'Animaciones a 0,5x y frecuencia máxima ayudan; otras opciones famosas no sirven o gastan batería. Te decimos cuál es cuál.',
        'Ver la guía', () => const DesarrolladorPage()),
    PasoGuia('Perfil Juegos y modo rendimiento', 'Con un toque: pantalla a su máximo de Hz, sin ahorro de batería y modo rendimiento en tus juegos.',
        'Abrir perfiles', () => const SistemaPage()),
    PasoGuia('Mejora la conexión', 'DNS rápido y datos móviles siempre listos para que no se corte al cambiar de Wi-Fi a datos.',
        'Ajustes de red', () => const DesarrolladorPage(categoria: CategoriaDev.red)),
  ]),
  Guia(Icons.smartphone, 'Revisar la pantalla', 'El toque falla o veo manchas', [
    PasoGuia('Prueba táctil', 'Pasa el dedo por toda la pantalla. Si una zona nunca se marca, es un fallo físico del panel.',
        'Hacer la prueba', () => const PruebaTactilPage()),
    PasoGuia('Píxeles y manchas', 'Colores sólidos para encontrar píxeles muertos, manchas o pantalla quemada.',
        'Ver colores', () => const PruebaColoresPage()),
    PasoGuia('Ajustes y arreglos', 'Sensibilidad para protectores, tiempo de mantener presionado y qué revisar si el toque falla.',
        'Ajustes de pantalla', () => const PantallaPage()),
  ]),
  Guia(Icons.support_agent, 'Necesito ayuda', 'Quiero hablar con alguien', [
    PasoGuia('Soporte por WhatsApp', 'Te atendemos personalmente. El mensaje sale con la versión de Optimo y tu modelo de teléfono para ayudarte más rápido.',
        'Abrir soporte', () => const SoportePage()),
  ]),
];

/// Asistente del modo guiado: elige qué quieres hacer y sigue los pasos.
class AsistentePage extends StatelessWidget {
  const AsistentePage({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Asistente')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('¿Qué quieres hacer hoy?', style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('Elige una opción y te llevamos paso a paso.', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          for (final g in guias) ...[
            TarjetaGuia(g),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class TarjetaGuia extends StatelessWidget {
  const TarjetaGuia(this.guia, {super.key});
  final Guia guia;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => GuiaPage(guia))),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: t.colorScheme.primaryContainer, borderRadius: BorderRadius.circular(16)),
              child: Icon(guia.icono, size: 30, color: t.colorScheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(guia.titulo, style: t.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
                Text(guia.subtitulo, style: t.textTheme.bodySmall),
              ]),
            ),
            Icon(Icons.chevron_right, color: t.colorScheme.primary),
          ]),
        ),
      ),
    );
  }
}

/// Una guía paso a paso.
class GuiaPage extends StatefulWidget {
  const GuiaPage(this.guia, {super.key});
  final Guia guia;

  @override
  State<GuiaPage> createState() => _GuiaPageState();
}

class _GuiaPageState extends State<GuiaPage> {
  int _paso = 0;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final pasos = widget.guia.pasos;
    final p = pasos[_paso];
    final ultimo = _paso == pasos.length - 1;
    return Scaffold(
      appBar: AppBar(title: Text(widget.guia.titulo)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            for (var i = 0; i < pasos.length; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: i <= _paso ? t.colorScheme.primary : t.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 12),
          Text('Paso ${_paso + 1} de ${pasos.length}', style: t.textTheme.labelLarge?.copyWith(color: t.colorScheme.primary)),
          const SizedBox(height: 24),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: Column(
              key: ValueKey(_paso),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.titulo, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Text(p.explicacion, style: t.textTheme.bodyLarge),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), boxShadow: brilloNeon(context)),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
              onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => p.destino())),
              icon: const Icon(Icons.arrow_forward),
              label: Text(p.boton),
            ),
          ),
          const Spacer(),
          Row(children: [
            if (_paso > 0) ...[
              Expanded(
                child: OutlinedButton(onPressed: () => setState(() => _paso--), child: const Text('Anterior')),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: FilledButton.tonal(
                onPressed: ultimo ? () => Navigator.pop(context) : () => setState(() => _paso++),
                child: Text(ultimo ? 'Terminar' : 'Siguiente paso'),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}
