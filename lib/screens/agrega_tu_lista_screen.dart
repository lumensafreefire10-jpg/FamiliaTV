import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import 'lista_invitado_dialog.dart';
import 'mis_listas_screen.dart';

/// Primera pantalla del modo invitado cuando no hay listas guardadas.
class AgregaTuListaScreen extends StatelessWidget {
  const AgregaTuListaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.playlist_add_rounded,
                  color: Paleta.acento,
                  size: 72,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Agrega tu lista',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Modo invitado · Usa tu propia lista de canales. Se guarda solo en este equipo.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Paleta.tenue),
                ),
                const SizedBox(height: 28),
                _opcion(
                  context,
                  app,
                  TipoLista.xtream,
                  Icons.dns_outlined,
                  'Xtream Codes',
                  'URL del servidor, usuario y contraseña',
                ),
                const SizedBox(height: 12),
                _opcion(
                  context,
                  app,
                  TipoLista.m3u,
                  Icons.link,
                  'Enlace M3U / M3U8',
                  'El enlace a tu archivo de lista',
                ),
                const SizedBox(height: 32),
                BloqueContactoInvitado(contacto: app.contactoPublico),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: app.salirDeInvitado,
                  child: const Text('Iniciar sesión con una cuenta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _opcion(
    BuildContext context,
    AppState app,
    TipoLista tipo,
    IconData icono,
    String titulo,
    String detalle,
  ) => Card(
    margin: EdgeInsets.zero,
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      leading: Icon(icono, color: Paleta.turquesa, size: 32),
      title: Text(
        titulo,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
      ),
      subtitle: Text(detalle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => mostrarListaInvitado(context, app, tipo: tipo),
    ),
  );
}
