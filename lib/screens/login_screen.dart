import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../app_state.dart';
import '../theme.dart';
import '../widgets/comunes.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final usuario = TextEditingController();
  final clave = TextEditingController();
  bool visible = false;

  @override
  void dispose() {
    usuario.dispose();
    clave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final contacto = app.contactoPublico;
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(
                  Icons.live_tv_rounded,
                  color: Paleta.acento,
                  size: 72,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Familia TV',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Tus canales y películas en un solo lugar',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Paleta.tenue),
                ),
                const SizedBox(height: 32),
                TextField(
                  controller: usuario,
                  textCapitalization: TextCapitalization.none,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Usuario',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: clave,
                  obscureText: !visible,
                  onSubmitted: (_) => _ingresar(app),
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: visible
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                      onPressed: () => setState(() => visible = !visible),
                      icon: Icon(
                        visible ? Icons.visibility_off : Icons.visibility,
                      ),
                    ),
                  ),
                ),
                if (app.error != null) ...[
                  const SizedBox(height: 12),
                  Text(app.error!, style: const TextStyle(color: Paleta.rojo)),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: app.ingresando ? null : () => _ingresar(app),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    child: app.ingresando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Ingresar'),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: app.ingresando ? null : app.entrarComoInvitado,
                  icon: const Icon(Icons.playlist_play_rounded),
                  label: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      'Entrar como invitado (usar mi propia lista)',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                if (contacto != null && contacto.whatsapp.isNotEmpty) ...[
                  const SizedBox(height: 36),
                  Text(
                    '¿No tienes cuenta o olvidaste tu clave? Contacta a soporte.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Paleta.tenue),
                  ),
                  const SizedBox(height: 10),
                  BotonWhatsapp(
                    contacto: contacto,
                    texto: 'Contactar soporte',
                    mensaje: 'Hola, quiero consultar sobre Familia TV.',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _ingresar(AppState app) =>
      app.ingresar(usuario.text.trim().toLowerCase(), clave.text);
}
