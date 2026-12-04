import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../theme.dart';

class CuentaEnUsoScreen extends StatelessWidget {
  const CuentaEnUsoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final conflicto = app.conflictoEquipo;
    final desplazado = conflicto?.motivo == 'desplazado';
    final otros = conflicto?.otros ?? const [];
    final primero = otros.isEmpty ? null : otros.first;
    final modelo = primero?.modelo.isNotEmpty == true
        ? primero!.modelo
        : 'otro equipo';
    final detalle = desplazado
        ? 'Se empezó a usar en $modelo. Solo se puede usar en un equipo a la vez.'
        : 'Ahora se está usando en $modelo${primero?.contenido == null ? '' : ' (viendo ${primero!.contenido})'}. Tu plan permite usarla en un solo equipo a la vez.';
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
                const Icon(Icons.devices, color: Paleta.ambar, size: 72),
                const SizedBox(height: 18),
                Text(
                  desplazado
                      ? 'Tu cuenta se abrió en otro equipo'
                      : 'Tu cuenta está abierta en otro equipo',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  detalle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Paleta.tenue, fontSize: 16),
                ),
                if (otros.length > 1) ...[
                  const SizedBox(height: 18),
                  for (final equipo in otros.skip(1))
                    Text(
                      '${equipo.modelo.isEmpty ? 'Otro equipo' : equipo.modelo}${equipo.contenido == null ? '' : ' · ${equipo.contenido}'}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Paleta.tenue),
                    ),
                ],
                if (app.error != null) ...[
                  const SizedBox(height: 16),
                  Text(
                    app.error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Paleta.rojo),
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: app.tomandoControl ? null : app.usarAqui,
                  child: app.tomandoControl
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Usar aquí'),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Se cerrará en el otro equipo al usarla aquí',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Paleta.tenue, fontSize: 12),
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
