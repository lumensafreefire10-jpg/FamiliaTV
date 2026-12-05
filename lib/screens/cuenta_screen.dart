import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'agregar_lista_dialog.dart';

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
              const SizedBox(height: 16),
              Card(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: Text(
                        'Mis listas',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    for (final lista in app.listas)
                      ListTile(
                        title: Text(app.etiquetaLista(lista)),
                        subtitle: app.listasSinRespuesta.contains(lista.id)
                            ? const Text('Sin respuesta')
                            : null,
                        selected: app.listaEnUsoId == lista.id,
                        leading: Icon(
                          app.listaEnUsoId == lista.id
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked,
                          color: app.listaEnUsoId == lista.id
                              ? Paleta.turquesa
                              : Paleta.tenue,
                        ),
                        trailing: app.esListaPersonal(lista)
                            ? IconButton(
                                tooltip: 'Quitar ${app.etiquetaLista(lista)}',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () =>
                                    _quitarLista(context, app, lista),
                              )
                            : null,
                        onTap: app.listaEnUsoId == lista.id
                            ? null
                            : () => app.elegirLista(lista.id),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                      child: OutlinedButton.icon(
                        onPressed: () => mostrarAgregarLista(context, app),
                        icon: const Icon(Icons.add),
                        label: const Text('Agregar lista personal'),
                      ),
                    ),
                  ],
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

  Future<void> _quitarLista(
    BuildContext context,
    AppState app,
    ListaXtream lista,
  ) async {
    final aceptar = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Quitar ${app.etiquetaLista(lista)}'),
        content: const Text('Se quitará solo de este equipo.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Quitar'),
          ),
        ],
      ),
    );
    if (aceptar != true || !context.mounted) return;
    try {
      await app.eliminarListaPersonal(lista.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No se pudo quitar la lista.')),
        );
      }
    }
  }
}
