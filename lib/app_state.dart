import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'services/actualizaciones_service.dart';
import 'services/supabase_service.dart';
import 'services/xtream_service.dart';
import 'services/historial_service.dart';

enum Pantalla { cargando, login, bloqueado, inicio, error }

class Contenido {
  List<Categoria> categorias = [];
  String? seleccion;
  List<StreamItem> items = [];
  bool cargando = false;
  bool cargandoCategorias = false;
  String? error;
  final Map<String?, List<StreamItem>> cache = {};
  int solicitud = 0;

  void limpiar() {
    categorias = [];
    seleccion = null;
    items = [];
    cargando = false;
    cargandoCategorias = false;
    error = null;
    cache.clear();
    solicitud++;
  }
}

class AppState extends ChangeNotifier {
  final SupabaseService supabase = SupabaseService();
  final ActualizacionesService actualizaciones = ActualizacionesService();
  Pantalla pantalla = Pantalla.cargando;
  Contacto? contactoPublico;
  Acceso? acceso;
  Rechazo? rechazo;
  XtreamService? xtream;
  final canales = Contenido();
  final peliculas = Contenido();
  final series = Contenido();
  final historial = HistorialService();
  String? error;
  bool ingresando = false;
  bool reintentando = false;
  int seccion = 0;
  DateTime? ultimaValidacion;
  DateTime? ultimaRevisionActualizacion;
  AvisoActualizacion? avisoActualizacion;
  int _validacion = 0;

  String get usuario => supabase.usuario;

  AppState() {
    historial.addListener(notifyListeners);
    if (supabase.tieneSesion) {
      validar();
    } else {
      _mostrarLogin();
    }
  }

  Future<void> _mostrarLogin([String? mensaje]) async {
    pantalla = Pantalla.login;
    error = mensaje;
    notifyListeners();
    final contacto = await supabase.contactoPublico();
    if (pantalla == Pantalla.login) {
      contactoPublico = contacto;
      notifyListeners();
    }
  }

  Future<void> ingresar(String nombre, String clave) async {
    if (ingresando) return;
    if (nombre.trim().isEmpty || clave.isEmpty) {
      error = 'Escribe tu usuario y contraseña.';
      notifyListeners();
      return;
    }
    ingresando = true;
    error = null;
    notifyListeners();
    try {
      await supabase.ingresar(nombre, clave);
      ingresando = false;
      await validar();
    } on AuthException catch (e) {
      ingresando = false;
      error = e.statusCode == '400' || e.statusCode == '401'
          ? 'Usuario o contraseña incorrectos.'
          : 'No se pudo ingresar. Revisa tu internet.';
      notifyListeners();
    } catch (_) {
      ingresando = false;
      error = 'No se pudo ingresar. Revisa tu internet.';
      notifyListeners();
    }
  }

  Future<void> cerrarSesion() async {
    _validacion++;
    _limpiarContenido();
    historial.cerrar();
    acceso = null;
    avisoActualizacion = null;
    ultimaRevisionActualizacion = null;
    rechazo = null;
    seccion = 0;
    try {
      await supabase.salir();
    } catch (_) {
      // La sesión local se presenta como cerrada aun sin conexión.
    }
    await _mostrarLogin();
  }

  Future<void> validar({bool silencioso = false}) async {
    if (!supabase.tieneSesion) {
      await _sesionExpirada();
      return;
    }
    final solicitud = ++_validacion;
    if (!silencioso) {
      pantalla = Pantalla.cargando;
      notifyListeners();
    } else if (pantalla == Pantalla.bloqueado) {
      reintentando = true;
      notifyListeners();
    }
    try {
      final resultado = await supabase.validar();
      if (solicitud != _validacion) return;
      ultimaValidacion = DateTime.now();
      reintentando = false;
      if (resultado is Acceso) {
        rechazo = null;
        acceso = resultado;
        final credencialesCambiaron = xtream?.credenciales != resultado.xtream;
        if (credencialesCambiaron) {
          _limpiarContenido();
          xtream = XtreamService(resultado.xtream);
          cargarCategorias(false);
          cargarCategorias(true);
          cargarCategoriasSeries();
          xtream!.cargarFormato().catchError((Object _) {});
        }
        final usuarioId = supabase.client.auth.currentUser?.id;
        if (usuarioId != null) {
          historial.abrir(usuarioId, resultado.xtream);
        }
        pantalla = Pantalla.inicio;
        unawaited(revisarActualizacion());
      } else if (resultado is Rechazo) {
        _limpiarContenido();
        historial.cerrar();
        acceso = null;
        avisoActualizacion = null;
        rechazo = resultado;
        pantalla = Pantalla.bloqueado;
      }
      notifyListeners();
    } catch (e) {
      if (solicitud != _validacion) return;
      reintentando = false;
      if (supabase.esSesionExpirada(e)) {
        await _sesionExpirada();
        return;
      }
      if (silencioso &&
          (pantalla == Pantalla.inicio || pantalla == Pantalla.bloqueado)) {
        notifyListeners();
        return;
      }
      error = 'No se pudo verificar tu cuenta. Revisa tu internet.';
      pantalla = Pantalla.error;
      notifyListeners();
    }
  }

  Future<void> _sesionExpirada() async {
    _validacion++;
    _limpiarContenido();
    historial.cerrar();
    acceso = null;
    avisoActualizacion = null;
    ultimaRevisionActualizacion = null;
    rechazo = null;
    try {
      await supabase.salir();
    } catch (_) {}
    await _mostrarLogin('Tu sesión expiró. Vuelve a ingresar.');
  }

  void alReanudar() {
    final ultima = ultimaValidacion;
    if ((pantalla == Pantalla.inicio || pantalla == Pantalla.bloqueado) &&
        (ultima == null ||
            DateTime.now().difference(ultima) > const Duration(seconds: 20))) {
      validar(silencioso: true);
    }
  }

  Future<void> revisarActualizacion() async {
    if (pantalla != Pantalla.inicio) return;
    final ahora = DateTime.now();
    if (ultimaRevisionActualizacion != null &&
        ahora.difference(ultimaRevisionActualizacion!) <
            const Duration(minutes: 15)) {
      return;
    }
    ultimaRevisionActualizacion = ahora;
    final plataforma = Platform.isAndroid
        ? 'android'
        : Platform.isWindows
        ? 'windows'
        : null;
    if (plataforma == null) return;
    try {
      final configuracion = await actualizaciones.cargar();
      final instalada = await PackageInfo.fromPlatform();
      final aviso = AvisoActualizacion.desdeConfiguracion(
        configuracion,
        plataforma: plataforma,
        versionActual: instalada.version,
        compilacionActual: int.tryParse(instalada.buildNumber) ?? 0,
      );
      if (pantalla == Pantalla.inicio) {
        avisoActualizacion = aviso;
        notifyListeners();
      }
    } catch (_) {
      // Sin conexión o sin metadatos de versión, la app sigue funcionando.
    }
  }

  void _limpiarContenido() {
    xtream?.cerrar();
    xtream = null;
    canales.limpiar();
    peliculas.limpiar();
    series.limpiar();
    notifyListeners();
  }

  Future<void> cargarCategorias(bool esPelicula) async {
    final contenido = esPelicula ? peliculas : canales;
    final api = xtream;
    if (api == null) return;
    contenido.cargandoCategorias = true;
    contenido.error = null;
    final solicitud = ++contenido.solicitud;
    notifyListeners();
    try {
      final categorias = await api.categorias(esPelicula);
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.categorias = categorias;
      contenido.cargandoCategorias = false;
      notifyListeners();
      await seleccionarCategoria(
        esPelicula,
        categorias.isEmpty ? null : categorias.first.id,
      );
    } catch (_) {
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cargandoCategorias = false;
      contenido.error = 'No se pudo conectar con la lista. Revisa tu internet.';
      notifyListeners();
    }
  }

  Future<void> seleccionarCategoria(bool esPelicula, String? id) async {
    final contenido = esPelicula ? peliculas : canales;
    final api = xtream;
    if (api == null) return;
    final solicitud = ++contenido.solicitud;
    contenido.seleccion = id;
    contenido.error = null;
    if (contenido.cache.containsKey(id)) {
      contenido.items = contenido.cache[id]!;
      contenido.cargando = false;
      notifyListeners();
      return;
    }
    contenido.items = [];
    contenido.cargando = true;
    notifyListeners();
    try {
      final items = await api.items(esPelicula, id);
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cache[id] = items;
      contenido.items = items;
      contenido.cargando = false;
      notifyListeners();
    } catch (_) {
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cargando = false;
      contenido.error = 'No se pudo conectar con la lista. Revisa tu internet.';
      notifyListeners();
    }
  }

  Future<void> cargarCategoriasSeries() async {
    final contenido = series;
    final api = xtream;
    if (api == null) return;
    contenido.cargandoCategorias = true;
    contenido.error = null;
    final solicitud = ++contenido.solicitud;
    notifyListeners();
    try {
      final categorias = await api.categoriasSeries();
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.categorias = categorias;
      contenido.cargandoCategorias = false;
      notifyListeners();
      await seleccionarCategoriaSerie(
        categorias.isEmpty ? null : categorias.first.id,
      );
    } catch (_) {
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cargandoCategorias = false;
      contenido.error = 'No se pudo conectar con la lista. Revisa tu internet.';
      notifyListeners();
    }
  }

  Future<void> seleccionarCategoriaSerie(String? id) async {
    final contenido = series;
    final api = xtream;
    if (api == null) return;
    final solicitud = ++contenido.solicitud;
    contenido.seleccion = id;
    contenido.error = null;
    if (contenido.cache.containsKey(id)) {
      contenido.items = contenido.cache[id]!;
      contenido.cargando = false;
      notifyListeners();
      return;
    }
    contenido.items = [];
    contenido.cargando = true;
    notifyListeners();
    try {
      final items = await api.series(id);
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cache[id] = items;
      contenido.items = items;
      contenido.cargando = false;
      notifyListeners();
    } catch (_) {
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cargando = false;
      contenido.error = 'No se pudo conectar con la lista. Revisa tu internet.';
      notifyListeners();
    }
  }

  void recargar() {
    final credenciales = acceso?.xtream;
    if (credenciales == null) return;
    _limpiarContenido();
    xtream = XtreamService(credenciales);
    cargarCategorias(false);
    cargarCategorias(true);
    cargarCategoriasSeries();
    xtream!.cargarFormato().catchError((Object _) {});
  }

  void cambiarSeccion(int value) {
    seccion = value;
    notifyListeners();
  }

  @override
  void dispose() {
    historial.removeListener(notifyListeners);
    historial.dispose();
    xtream?.cerrar();
    super.dispose();
  }
}
