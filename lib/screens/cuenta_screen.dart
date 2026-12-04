import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

class CuentaScreen extends StatelessWidget {
  const CuentaScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final acceso = app.acceso!;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.account_circle,
                color: Paleta.turquesa,
                size: 68,
              ),
              const SizedBox(height: 16),
              Text(
                acceso.nombre,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Usuario: ${app.usuario}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Paleta.tenue),
              ),
              if (app.listaEnUso != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Lista en uso: ${app.etiquetaLista(app.listaEnUso!)}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Paleta.tenue),
                ),
              ],
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    children: [
                      Text(
                        'Vence el ${fechaPeru(acceso.vence)}',
                        style: const TextStyle(fontSize: 18),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${acceso.diasRestantes} días restantes',
                        style: const TextStyle(color: Paleta.tenue),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              BotonWhatsapp(
                contacto: acceso.contacto,
                texto: 'Contactar soporte para renovar',
                mensaje:
                    'Hola, soy ${acceso.nombre} (usuario: ${app.usuario}). Quiero renovar mi mes de Familia TV.',
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: app.recargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Recargar canales, películas y series'),
              ),
              TextButton(
                onPressed: app.cerrarSesion,
                child: const Text('Cerrar sesión'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
