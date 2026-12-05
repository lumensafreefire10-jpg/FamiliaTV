import 'package:flutter/material.dart';
import '../app_state.dart';

Future<void> mostrarAgregarLista(BuildContext context, AppState app) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _AgregarListaDialog(app: app),
    );

class _AgregarListaDialog extends StatefulWidget {
  const _AgregarListaDialog({required this.app});
  final AppState app;

  @override
  State<_AgregarListaDialog> createState() => _AgregarListaDialogState();
}

class _AgregarListaDialogState extends State<_AgregarListaDialog> {
  final url = TextEditingController();
  final usuario = TextEditingController();
  final password = TextEditingController();
  bool guardando = false;
  bool mostrarPassword = false;
  String? error;

  @override
  void dispose() {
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
      await widget.app.agregarListaPersonal(
        url.text,
        usuario.text,
        password.text,
      );
      if (mounted) Navigator.of(context).pop();
    } on FormatException catch (e) {
      if (mounted) setState(() => error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'No se pudo agregar la lista. Inténtalo otra vez.',
        );
      }
    } finally {
      if (mounted) setState(() => guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !guardando,
    child: AlertDialog(
      title: const Text('Agregar lista personal'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Necesitas los datos Xtream: URL base, usuario y contraseña.',
              ),
              const SizedBox(height: 16),
              TextField(
                controller: url,
                enabled: !guardando,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'URL base',
                  hintText: 'http://servidor:puerto',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: usuario,
                enabled: !guardando,
                textInputAction: TextInputAction.next,
                autocorrect: false,
                decoration: const InputDecoration(labelText: 'Usuario Xtream'),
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
                  labelText: 'Contraseña Xtream',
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
                      mostrarPassword ? Icons.visibility_off : Icons.visibility,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Esta lista se guarda solo en este equipo y no se sincroniza.',
                style: TextStyle(fontSize: 12),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: Colors.redAccent)),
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
              : const Text('Agregar'),
        ),
      ],
    ),
  );
}
