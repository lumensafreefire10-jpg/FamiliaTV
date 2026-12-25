import 'package:flutter/material.dart';
import '../app_state.dart';
import '../models.dart';
import '../theme.dart';

/// Agrega (o edita, con [editar]) una lista del modo invitado.
/// Devuelve la lista guardada, o null si se canceló.
Future<ListaXtream?> mostrarListaInvitado(
  BuildContext context,
  AppState app, {
  TipoLista tipo = TipoLista.xtream,
  ListaXtream? editar,
}) => showDialog<ListaXtream>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _ListaInvitadoDialog(
    app: app,
    tipo: editar?.tipo ?? tipo,
    editar: editar,
  ),
);

class _ListaInvitadoDialog extends StatefulWidget {
  const _ListaInvitadoDialog({
    required this.app,
    required this.tipo,
    this.editar,
  });
  final AppState app;
  final TipoLista tipo;
  final ListaXtream? editar;

  @override
  State<_ListaInvitadoDialog> createState() => _ListaInvitadoDialogState();
}

class _ListaInvitadoDialogState extends State<_ListaInvitadoDialog> {
  late TipoLista tipo = widget.tipo;
  late final nombre = TextEditingController(text: widget.editar?.nombre);
  late final url = TextEditingController(text: widget.editar?.url);
  late final usuario = TextEditingController(text: widget.editar?.usuario);
  late final password = TextEditingController(text: widget.editar?.password);
  bool guardando = false;
  bool mostrarPassword = false;
  String? error;

  @override
  void dispose() {
    nombre.dispose();
    url.dispose();
    usuario.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (guardando) return;
    setState(() {
      guardando = true;
      error = null;
    });
    try {
      final lista = await widget.app.guardarListaInvitado(
        id: widget.editar?.id,
        tipo: tipo,
        nombre: nombre.text,
        url: url.text,
        usuario: usuario.text,
        password: password.text,
      );
      if (mounted) Navigator.of(context).pop(lista);
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'No se pudo guardar la lista. Inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final esXtream = tipo == TipoLista.xtream;
    return PopScope(
      canPop: !guardando,
      child: AlertDialog(
        title: Text(widget.editar == null ? 'Agrega tu lista' : 'Editar lista'),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<TipoLista>(
                  segments: const [
                    ButtonSegment(
                      value: TipoLista.xtream,
                      icon: Icon(Icons.dns_outlined),
                      label: Text('Xtream Codes'),
                    ),
                    ButtonSegment(
                      value: TipoLista.m3u,
                      icon: Icon(Icons.link),
                      label: Text('Enlace M3U'),
                    ),
                  ],
                  selected: {tipo},
                  onSelectionChanged: guardando
                      ? null
                      : (valor) => setState(() {
                          tipo = valor.first;
                          error = null;
                        }),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nombre,
                  enabled: !guardando,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Nombre (opcional)',
                    hintText: 'Ej. Lista de la casa',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: url,
                  enabled: !guardando,
                  keyboardType: TextInputType.url,
                  textInputAction: esXtream
                      ? TextInputAction.next
                      : TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  onSubmitted: esXtream ? null : (_) => _guardar(),
                  decoration: InputDecoration(
                    labelText: esXtream
                        ? 'URL del servidor'
                        : 'URL del archivo M3U / M3U8',
                    hintText: esXtream
                        ? 'http://servidor:puerto'
                        : 'http://servidor/lista.m3u',
                  ),
                ),
                if (esXtream) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: usuario,
                    enabled: !guardando,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(labelText: 'Usuario'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: password,
                    enabled: !guardando,
                    obscureText: !mostrarPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    onSubmitted: (_) => _guardar(),
                    decoration: InputDecoration(
                      labelText: 'Contraseña',
                      suffixIcon: IconButton(
                        tooltip: mostrarPassword
                            ? 'Ocultar contraseña'
                            : 'Mostrar contraseña',
                        onPressed: guardando
                            ? null
                            : () => setState(
                                () => mostrarPassword = !mostrarPassword,
                              ),
                        icon: Icon(
                          mostrarPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Se guarda solo en este equipo y no se envía a Familia TV.',
                  style: TextStyle(fontSize: 12, color: Paleta.tenue),
                ),
                if (guardando) ...[
                  const SizedBox(height: 12),
                  Text(
                    esXtream
                        ? 'Comprobando la lista…'
                        : 'Descargando la lista… puede tardar si es grande.',
                    style: const TextStyle(color: Paleta.tenue),
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: const TextStyle(color: Paleta.rojo)),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: guardando ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: guardando ? null : _guardar,
            child: guardando
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Guardar'),
          ),
        ],
      ),
    );
  }
}
