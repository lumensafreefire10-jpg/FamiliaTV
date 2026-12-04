import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

class SinListasScreen extends StatelessWidget {
  const SinListasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final contacto = app.acceso?.contacto;
    final nombre = contacto?.nombre.trim().isNotEmpty == true
        ? contacto!.nombre
        : 'soporte';
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.wifi_off, color: Paleta.ambar, size: 72),
                const SizedBox(height: 18),
                const Text(
                  'No se pudo conectar con ninguna lista',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(
                  'Revisa tu internet o escribe a $nombre.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Paleta.tenue),
                ),
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: app.recargar,
                  child: const Text('Reintentar'),
                ),
                if (contacto != null && contacto.whatsapp.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  BotonWhatsapp(
                    contacto: contacto,
                    texto: 'Escribir por WhatsApp',
                    mensaje:
                        'Hola, no puedo conectar con ninguna lista de Familia TV.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
