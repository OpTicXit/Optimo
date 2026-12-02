import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../comun/logo.dart';
import '../providers.dart';

/// Número de soporte por WhatsApp (sin "+" ni espacios, formato de wa.me).
const numeroSoporte = '573024432590';
const numeroSoporteVisible = '+57 302 443 2590';

enum MotivoSoporte { problema, sugerencia, shizuku, otro }

const textosMotivo = {
  MotivoSoporte.problema: 'Tengo un problema',
  MotivoSoporte.sugerencia: 'Tengo una sugerencia',
  MotivoSoporte.shizuku: 'Ayuda con Shizuku',
  MotivoSoporte.otro: 'Otra consulta',
};

/// Enlace de WhatsApp con un mensaje listo. Lleva la versión y el modelo para ayudar más rápido;
/// el usuario lo ve y decide si lo envía.
Uri enlaceWhatsApp({required MotivoSoporte motivo, String? version, String? equipo}) {
  final partes = [
    'Hola, escribo desde Optimo.',
    '${textosMotivo[motivo]}:',
    '',
    '',
    '—',
    if (version != null) 'Versión de Optimo: $version',
    if (equipo != null) 'Teléfono: $equipo',
  ];
  return Uri.https('wa.me', '/$numeroSoporte', {'text': partes.join('\n')});
}

class SoportePage extends ConsumerStatefulWidget {
  const SoportePage({super.key});

  @override
  ConsumerState<SoportePage> createState() => _SoportePageState();
}

class _SoportePageState extends ConsumerState<SoportePage> {
  MotivoSoporte _motivo = MotivoSoporte.problema;

  Future<void> _abrir() async {
    final v = ref.read(versionProvider).value;
    final i = ref.read(infoProvider).value;
    final uri = enlaceWhatsApp(
      motivo: _motivo,
      version: v == null ? null : '${v.$1} (${v.$2})',
      equipo: i == null ? null : '${i.fabricante} ${i.modelo}, Android ${i.android}'.trim(),
    );
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp. Escríbenos al $numeroSoporteVisible.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Soporte')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Center(child: LogoOptimo(tamano: 84)),
          const SizedBox(height: 16),
          Text('¿Necesitas ayuda?', textAlign: TextAlign.center, style: t.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Text(
            'Escríbenos por WhatsApp y te respondemos personalmente. El mensaje sale listo con la versión de Optimo '
            'y el modelo de tu teléfono; puedes editarlo antes de enviarlo.',
            textAlign: TextAlign.center,
            style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 20),
          Text('¿Sobre qué es?', style: t.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in MotivoSoporte.values)
              ChoiceChip(label: Text(textosMotivo[m]!), selected: _motivo == m, onSelected: (_) => setState(() => _motivo = m)),
          ]),
          const SizedBox(height: 24),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF25D366),
              foregroundColor: const Color(0xFF04210F),
              minimumSize: const Size.fromHeight(56),
            ),
            onPressed: _abrir,
            icon: const Icon(Icons.chat),
            label: const Text('Escribir por WhatsApp'),
          ),
          const SizedBox(height: 8),
          Text(numeroSoporteVisible, textAlign: TextAlign.center, style: t.textTheme.bodySmall),
          const SizedBox(height: 28),
          Text('Antes de escribir, quizá te sirva', style: t.textTheme.titleSmall),
          const _Faq('¿Por qué Optimo no acelera la RAM?',
              'Android administra la RAM solo. Optimo mejora lo que sí se nota: espacio libre, animaciones, apps optimizadas y temperatura.'),
          const _Faq('No me aparece "Dar permiso a Optimo" en Shizuku',
              'Revisa que Shizuku diga "está activo". Si lo iniciaste con Optimo abierto, vuelve a Optimo: se actualiza solo.'),
          const _Faq('La actualización dice "Firma distinta"',
              'Esa versión se firmó con otra clave. Desinstala Optimo e instala la nueva una vez; las siguientes se instalan encima.'),
        ],
      ),
    );
  }
}

class _Faq extends StatelessWidget {
  const _Faq(this.pregunta, this.respuesta);
  final String pregunta, respuesta;

  @override
  Widget build(BuildContext context) => ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(pregunta, style: const TextStyle(fontWeight: FontWeight.w600)),
        childrenPadding: const EdgeInsets.only(bottom: 12),
        expandedAlignment: Alignment.centerLeft,
        children: [Text(respuesta)],
      );
}
