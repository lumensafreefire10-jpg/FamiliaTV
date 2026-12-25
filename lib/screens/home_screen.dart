import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../app_state.dart';
import '../models.dart';
import '../services/actualizaciones_service.dart';
import '../theme.dart';
import '../widgets/comunes.dart';
import 'biblioteca_screen.dart';
import 'cuenta_screen.dart';
import 'inicio_screen.dart';
import 'mis_listas_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool mostrarBarra = true;

  bool _alDesplazar(UserScrollNotification evento) {
    if (evento.metrics.axis != Axis.vertical ||
        evento.direction == ScrollDirection.idle) {
      return false;
    }
    final mostrar = evento.direction == ScrollDirection.forward;
    if (mostrarBarra != mostrar) {
      setState(() => mostrarBarra = mostrar);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    if (app.avisoLista != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || app.avisoLista == null) return;
        final mensaje = app.avisoLista!;
        app.consumirAvisoLista();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(mensaje)));
      });
    }
    if (app.avisoSesion != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || app.avisoSesion == null) return;
        final mensaje = app.avisoSesion!;
        app.consumirAvisoSesion();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(mensaje)));
      });
    }
    final ancho = MediaQuery.sizeOf(context).width;
    final amplio =
        ancho >= 900 ||
        (ancho >= 600 &&
            MediaQuery.navigationModeOf(context) == NavigationMode.directional);
    final acceso = app.acceso;
    final etiquetaCuenta = app.modoInvitado ? 'Mis listas' : 'Mi cuenta';
    final iconoCuenta = app.modoInvitado
        ? Icons.playlist_play_outlined
        : Icons.person_outline;
    final iconoCuentaElegido = app.modoInvitado
        ? Icons.playlist_play
        : Icons.person;
    final contenido = Column(
      children: [
        if (app.modoInvitado) const _FranjaInvitado(),
        if (app.avisoActualizacion != null)
          _FranjaActualizacion(aviso: app.avisoActualizacion!),
        if (acceso != null && acceso.diasRestantes <= acceso.diasAviso)
          _FranjaVencimiento(acceso: acceso, usuario: app.usuario),
        Expanded(
          child: IndexedStack(
            index: app.seccion,
            children: [
              const InicioScreen(),
              const BibliotecaScreen(soloCanales: true),
              const BibliotecaScreen(),
              app.modoInvitado ? const MisListasScreen() : const CuentaScreen(),
            ],
          ),
        ),
      ],
    );
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 50,
        title: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.live_tv_rounded, color: Paleta.acento),
            SizedBox(width: 10),
            Text('Familia TV'),
          ],
        ),
      ),
      body: amplio
          ? Row(
              children: [
                NavigationRail(
                  backgroundColor: Paleta.tarjeta,
                  indicatorColor: Paleta.turquesa.withValues(alpha: .17),
                  selectedIconTheme: const IconThemeData(
                    color: Paleta.turquesa,
                  ),
                  selectedLabelTextStyle: const TextStyle(
                    color: Paleta.turquesa,
                    fontWeight: FontWeight.w700,
                  ),
                  selectedIndex: app.seccion,
                  onDestinationSelected: app.cambiarSeccion,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    const NavigationRailDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: Icon(Icons.home),
                      label: Text('Inicio'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.live_tv_outlined),
                      selectedIcon: Icon(Icons.live_tv),
                      label: Text('TV en vivo'),
                    ),
                    const NavigationRailDestination(
                      icon: Icon(Icons.movie_outlined),
                      selectedIcon: Icon(Icons.movie),
                      label: Text('Biblioteca'),
                    ),
                    NavigationRailDestination(
                      icon: Icon(iconoCuenta),
                      selectedIcon: Icon(iconoCuentaElegido),
                      label: Text(etiquetaCuenta),
                    ),
                  ],
                ),
                const VerticalDivider(width: 1, color: Paleta.borde),
                Expanded(child: contenido),
              ],
            )
          : NotificationListener<UserScrollNotification>(
              onNotification: _alDesplazar,
              child: contenido,
            ),
      bottomNavigationBar: amplio
          ? null
          : AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: mostrarBarra
                  ? SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(28),
                          child: NavigationBar(
                            height: 60,
                            backgroundColor: Paleta.tarjeta,
                            indicatorColor: Paleta.turquesa.withValues(
                              alpha: .16,
                            ),
                            selectedIndex: app.seccion,
                            onDestinationSelected: (indice) {
                              setState(() => mostrarBarra = true);
                              app.cambiarSeccion(indice);
                            },
                            destinations: [
                              const NavigationDestination(
                                icon: Icon(Icons.home_outlined),
                                selectedIcon: Icon(
                                  Icons.home,
                                  color: Paleta.turquesa,
                                ),
                                label: 'Inicio',
                              ),
                              const NavigationDestination(
                                icon: Icon(Icons.live_tv_outlined),
                                selectedIcon: Icon(
                                  Icons.live_tv,
                                  color: Paleta.turquesa,
                                ),
                                label: 'TV en vivo',
                              ),
                              const NavigationDestination(
                                icon: Icon(Icons.movie_outlined),
                                selectedIcon: Icon(
                                  Icons.movie,
                                  color: Paleta.turquesa,
                                ),
                                label: 'Biblioteca',
                              ),
                              NavigationDestination(
                                icon: Icon(iconoCuenta),
                                selectedIcon: Icon(
                                  iconoCuentaElegido,
                                  color: Paleta.turquesa,
                                ),
                                label: etiquetaCuenta,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
    );
  }
}

class _FranjaInvitado extends StatelessWidget {
  const _FranjaInvitado();

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: Paleta.tarjeta2,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
    child: const Row(
      children: [
        Icon(Icons.person_outline, color: Paleta.tenue, size: 16),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'Modo invitado · Usando tu propia lista',
            style: TextStyle(color: Paleta.tenue, fontSize: 12.5),
          ),
        ),
      ],
    ),
  );
}

class _FranjaActualizacion extends StatelessWidget {
  const _FranjaActualizacion({required this.aviso});

  final AvisoActualizacion aviso;

  Future<void> _abrir(BuildContext context) async {
    try {
      if (await launchUrl(aviso.enlace, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No se pudo abrir el enlace de descarga.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: Paleta.turquesa.withValues(alpha: .13),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Row(
      children: [
        const Icon(Icons.system_update, color: Paleta.turquesa),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Nueva versión ${aviso.version}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                aviso.mensaje,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Paleta.tenue),
              ),
            ],
          ),
        ),
        TextButton(
          onPressed: () => _abrir(context),
          child: const Text('Descargar'),
        ),
      ],
    ),
  );
}

class _FranjaVencimiento extends StatelessWidget {
  const _FranjaVencimiento({required this.acceso, required this.usuario});
  final Acceso acceso;
  final String usuario;
  @override
  Widget build(BuildContext context) {
    final dias = acceso.diasRestantes;
    final texto = dias <= 0
        ? 'Tu cuenta vence hoy'
        : dias == 1
        ? 'Tu cuenta vence mañana'
        : 'Tu cuenta vence en $dias días';
    return Container(
      color: Paleta.ambar.withValues(alpha: .14),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Paleta.ambar),
          const SizedBox(width: 8),
          Expanded(
            child: Text(texto, style: const TextStyle(color: Paleta.ambar)),
          ),
          TextButton(
            onPressed: () => abrirWhatsapp(
              context,
              acceso.contacto,
              'Hola, soy ${acceso.nombre} (usuario: $usuario). Quiero renovar mi mes de Familia TV.',
            ),
            child: const Text('Renovar'),
          ),
        ],
      ),
    );
  }
}
