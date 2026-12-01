import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

class BloqueoScreen extends StatelessWidget {
  const BloqueoScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final bloqueo = app.rechazo!;
    final contacto = bloqueo.contacto;
    final nombre = bloqueo.nombre.isEmpty ? app.usuario : bloqueo.nombre;
    final saludo = nombre.isEmpty ? 'Hola' : 'Hola, $nombre';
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
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Paleta.ambar,
                  size: 72,
                ),
                const SizedBox(height: 16),
                Text(
                  saludo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 21),
                ),
                const SizedBox(height: 10),
                Text(
                  bloqueo.titulo,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  bloqueo.detalle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Paleta.tenue, fontSize: 16),
                ),
                if (contacto.mensaje.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Text(
                        contacto.mensaje,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ],
                if (contacto.whatsapp.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  BotonWhatsapp(
                    contacto: contacto,
                    texto: 'Contactar soporte',
                    mensaje:
                        'Hola, soy $nombre (usuario: ${app.usuario}). Quiero ${bloqueo.pedido} de Familia TV.',
                  ),
                ],
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: app.reintentando
                      ? null
                      : () => app.validar(silencioso: true),
                  child: app.reintentando
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Ya me activaron, volver a intentar'),
                ),
                TextButton(
                  onPressed: app.cerrarSesion,
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
