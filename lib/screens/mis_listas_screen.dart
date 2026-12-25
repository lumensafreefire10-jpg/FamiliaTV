import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'lista_invitado_dialog.dart';

/// Pestaña "Mis listas" del modo invitado.
class MisListasScreen extends StatelessWidget {
  const MisListasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(
                Icons.playlist_play_rounded,
                color: Paleta.turquesa,
                size: 68,
              ),
              const SizedBox(height: 12),
              const Text(
                'Mis listas',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const Text(
                'Modo invitado · Se guardan solo en este equipo',
                textAlign: TextAlign.center,
                style: TextStyle(color: Paleta.tenue),
              ),
              const SizedBox(height: 20),
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final lista in app.listas) _fila(context, app, lista),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => mostrarListaInvitado(context, app),
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar lista'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: SwitchListTile(
                  title: const Text('Ocultar contenido para adultos'),
                  value: app.ocultarAdultosInvitado,
                  activeThumbColor: Paleta.turquesa,
                  onChanged: app.cambiarOcultarAdultos,
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: app.listaElegidaId == null ? null : app.recargar,
                icon: const Icon(Icons.refresh),
                label: const Text('Actualizar lista'),
              ),
              const SizedBox(height: 20),
              BloqueContactoInvitado(contacto: app.contactoPublico),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: app.salirDeInvitado,
                icon: const Icon(Icons.login),
                label: const Text('Iniciar sesión con una cuenta'),
              ),
              const SizedBox(height: 6),
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Paleta.rojo),
                onPressed: () => _borrarTodo(context, app),
                child: const Text('Borrar mis listas'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fila(BuildContext context, AppState app, ListaXtream lista) {
    final enUso = app.listaEnUsoId == lista.id;
    final detalle = <String>[
      lista.tipo == TipoLista.m3u ? 'Enlace M3U' : 'Xtream Codes',
      if (lista.tipo == TipoLista.xtream)
        AppState.estadoListaTexto(lista.estado),
      if (lista.vence != null) 'Vence el ${fechaPeru(lista.vence)}',
      if (app.listasSinRespuesta.contains(lista.id)) 'Sin respuesta',
    ].join(' · ');
    return ListTile(
      title: Text(app.etiquetaLista(lista)),
      subtitle: Text(detalle),
      selected: enUso,
      leading: Icon(
        enUso ? Icons.radio_button_checked : Icons.radio_button_unchecked,
        color: enUso ? Paleta.turquesa : Paleta.tenue,
      ),
      trailing: PopupMenuButton<String>(
        tooltip: 'Opciones de ${app.etiquetaLista(lista)}',
        onSelected: (accion) {
          if (accion == 'editar') {
            mostrarListaInvitado(context, app, editar: lista);
          } else {
            _borrarLista(context, app, lista);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'editar', child: Text('Editar')),
          PopupMenuItem(value: 'borrar', child: Text('Borrar')),
        ],
      ),
      onTap: enUso ? null : () => app.elegirLista(lista.id),
    );
  }

  Future<void> _borrarLista(
    BuildContext context,
    AppState app,
    ListaXtream lista,
  ) async {
    final aceptar = await _confirmar(
      context,
      'Borrar ${app.etiquetaLista(lista)}',
      'Se borrará de este equipo.',
      'Borrar',
    );
    if (!aceptar || !context.mounted) return;
    try {
      await app.eliminarListaInvitado(lista.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo borrar la lista.')),
        );
      }
    }
  }

  Future<void> _borrarTodo(BuildContext context, AppState app) async {
    final aceptar = await _confirmar(
      context,
      'Borrar mis listas',
      'Se borrarán todas tus listas de este equipo. Esta acción no se puede deshacer.',
      'Borrar todo',
    );
    if (!aceptar || !context.mounted) return;
    final mensajero = ScaffoldMessenger.of(context);
    try {
      await app.borrarListasInvitado();
    } catch (_) {
      mensajero.showSnackBar(
        const SnackBar(content: Text('No se pudieron borrar tus listas.')),
      );
    }
  }

  Future<bool> _confirmar(
    BuildContext context,
    String titulo,
    String texto,
    String accion,
  ) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(titulo),
          content: Text(texto),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Paleta.rojo),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(accion),
            ),
          ],
        ),
      ) ==
      true;
}

/// "¿Quieres una cuenta? Escríbele a …" con el botón de WhatsApp.
/// No se muestra si no se pudo leer el contacto público.
class BloqueContactoInvitado extends StatelessWidget {
  const BloqueContactoInvitado({super.key, required this.contacto});
  final Contacto? contacto;

  @override
  Widget build(BuildContext context) {
    final contacto = this.contacto;
    if (contacto == null || contacto.whatsapp.isEmpty) {
      return const SizedBox.shrink();
    }
    final nombre = contacto.nombre.trim().isNotEmpty
        ? contacto.nombre.trim()
        : 'soporte';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '¿Quieres una cuenta? Escríbele a $nombre.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Paleta.tenue),
        ),
        const SizedBox(height: 10),
        BotonWhatsapp(
          contacto: contacto,
          texto: 'Escribir a $nombre',
          mensaje: 'Hola, quiero una cuenta de Familia TV.',
        ),
      ],
    );
  }
}
