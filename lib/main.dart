import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:media_kit/media_kit.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'app_state.dart';
import 'config.dart';
import 'screens/agrega_tu_lista_screen.dart';
import 'screens/bloqueo_screen.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';
import 'screens/cuenta_en_uso_screen.dart';
import 'screens/sin_listas_screen.dart';
import 'services/plataforma.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await Supabase.initialize(
    url: Config.supabaseUrl,
    publishableKey: Config.supabaseAnonKey,
  );
  await Plataforma.iniciarVentana();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const FamiliaTvApp(),
    ),
  );
}

class FamiliaTvApp extends StatefulWidget {
  const FamiliaTvApp({super.key});
  @override
  State<FamiliaTvApp> createState() => _FamiliaTvAppState();
}

class _FamiliaTvAppState extends State<FamiliaTvApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      context.read<AppState>().alReanudar();
    } else {
      context.read<AppState>().alPausar();
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Familia TV',
    locale: const Locale('es', 'PE'),
    supportedLocales: const [Locale('es', 'PE')],
    localizationsDelegates: const [
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    debugShowCheckedModeBanner: false,
    theme: tema(),
    home: Consumer<AppState>(
      builder: (context, app, _) => switch (app.pantalla) {
        Pantalla.cargando => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircularProgressIndicator(),
                const SizedBox(height: 16),
                Text(
                  app.modoInvitado
                      ? 'Cargando tu lista…'
                      : 'Verificando tu cuenta…',
                ),
              ],
            ),
          ),
        ),
        Pantalla.login => const LoginScreen(),
        Pantalla.bloqueado => const BloqueoScreen(),
        Pantalla.sinListas => const SinListasScreen(),
        Pantalla.invitadoSinListas => const AgregaTuListaScreen(),
        Pantalla.cuentaEnUso => const CuentaEnUsoScreen(),
        Pantalla.inicio => const HomeScreen(),
        Pantalla.error => Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(app.error ?? 'No se pudo verificar tu cuenta.'),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: app.validar,
                  child: const Text('Reintentar'),
                ),
                TextButton(
                  onPressed: app.cerrarSesion,
                  child: const Text('Cerrar sesión'),
                ),
              ],
            ),
          ),
        ),
      },
    ),
  );
}
