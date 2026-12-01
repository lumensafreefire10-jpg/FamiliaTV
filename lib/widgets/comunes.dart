import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models.dart';
import '../theme.dart';

Future<void> abrirWhatsapp(
  BuildContext context,
  Contacto contacto,
  String mensaje,
) async {
  if (contacto.whatsapp.isEmpty) return;
  final uri = Uri.https('wa.me', '/${contacto.whatsapp}', {'text': mensaje});
  try {
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo abrir WhatsApp.')),
      );
    }
  }
}

class BotonWhatsapp extends StatelessWidget {
  const BotonWhatsapp({
    super.key,
    required this.contacto,
    required this.texto,
    required this.mensaje,
  });
  final Contacto contacto;
  final String texto;
  final String mensaje;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    style: FilledButton.styleFrom(
      backgroundColor: Paleta.whatsapp,
      foregroundColor: Colors.black,
    ),
    onPressed: contacto.whatsapp.isEmpty
        ? null
        : () => abrirWhatsapp(context, contacto, mensaje),
    icon: const Icon(Icons.chat_bubble_outline),
    label: Text(texto),
  );
}

class ImagenRed extends StatelessWidget {
  const ImagenRed({
    super.key,
    required this.url,
    required this.icono,
    this.fit = BoxFit.cover,
  });
  final String? url;
  final IconData icono;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    if (url == null) return _fallback();
    return CachedNetworkImage(
      imageUrl: url!,
      fit: fit,
      errorWidget: (_, _, _) => _fallback(),
      placeholder: (_, _) => _fallback(),
    );
  }

  Widget _fallback() => ColoredBox(
    color: Paleta.tarjeta2,
    child: Center(child: Icon(icono, color: Paleta.tenue, size: 32)),
  );
}

class AvisoError extends StatelessWidget {
  const AvisoError({super.key, required this.reintentar});
  final VoidCallback reintentar;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.wifi_off, color: Paleta.rojo, size: 48),
          const SizedBox(height: 12),
          const Text(
            'No se pudo conectar con la lista. Revisa tu internet.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            onPressed: reintentar,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    ),
  );
}
