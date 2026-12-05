import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'services/actualizaciones_service.dart';
import 'services/filtro_adultos.dart';
import 'services/listas_personales_service.dart';
import 'services/sesion_equipo_service.dart';
import 'services/supabase_service.dart';
import 'services/xtream_service.dart';
import 'services/historial_service.dart';

enum Pantalla {
  cargando,
  login,
  bloqueado,
  sinListas,
  cuentaEnUso,
  inicio,
  error,
}

class Contenido {
  List<Categoria> categorias = [];
  String? seleccion;
  List<StreamItem> items = [];
  bool cargando = false;
  bool cargandoCategorias = false;
  String? error;
  final Map<String?, List<StreamItem>> cache = {};
  List<Categoria>? categoriasCache;
  int solicitud = 0;

  void limpiar({bool borrarCache = true}) {
    categorias = [];
    seleccion = null;
    items = [];
    cargando = false;
    cargandoCategorias = false;
    error = null;
    if (borrarCache) {
      cache.clear();
      categoriasCache = null;
    }
    solicitud++;
  }
}

class _Catalogos {
  final canales = Contenido();
  final peliculas = Contenido();
  final series = Contenido();

  void limpiar({bool borrarCache = true}) {
    canales.limpiar(borrarCache: borrarCache);
    peliculas.limpiar(borrarCache: borrarCache);
    series.limpiar(borrarCache: borrarCache);
  }
}

class AppState extends ChangeNotifier {
  final SupabaseService supabase = SupabaseService();
  late final SesionEquipoService sesionEquipo = SesionEquipoService(
    supabase.client,
  );
  final ActualizacionesService actualizaciones = ActualizacionesService();
  final ListasPersonalesService listasPersonales = ListasPersonalesService();
  Pantalla pantalla = Pantalla.cargando;
  Contacto? contactoPublico;
  Acceso? acceso;
  Rechazo? rechazo;
  XtreamService? xtream;
  final Map<int, _Catalogos> _catalogos = {};
  final _Catalogos _vacios = _Catalogos();
  int? listaElegidaId;
  int? listaEnUsoId;
  final Set<int> listasSinRespuesta = {};
  List<ListaXtream> _listasPersonales = [];
  String? _usuarioListasPersonales;
  String? avisoLista;
  String? avisoSesion;
  RespuestaSesionEquipo? conflictoEquipo;
  bool tomandoControl = false;
  bool _sesionTomada = false;
  bool _primerPlano = true;
  bool _inicioForzadoEnCurso = false;
  Map<String, dynamic>? _avisoPendiente;
  Timer? _temporizadorLatido;
  int _cambioLista = 0;
  Contenido get canales => (_catalogos[listaEnUsoId] ?? _vacios).canales;
  Contenido get peliculas => (_catalogos[listaEnUsoId] ?? _vacios).peliculas;
  Contenido get series => (_catalogos[listaEnUsoId] ?? _vacios).series;
  FiltroAdultos get filtro => FiltroAdultos(
    ocultar: acceso?.ocultarAdultos ?? true,
    palabras: acceso?.palabrasAdultos,
  );
  List<ListaXtream> get listas => [...?acceso?.listas, ..._listasPersonales];
  ListaXtream? get listaEnUso {
    for (final lista in listas) {
      if (lista.id == listaEnUsoId) return lista;
    }
    return null;
  }

  String etiquetaLista(ListaXtream lista) {
    final indice = listas.indexWhere((e) => e.id == lista.id);
    return indice < 0 ? 'Lista' : 'Lista ${indice + 1}';
  }

  bool esListaPersonal(ListaXtream lista) => lista.id < 0;

  List<Categoria> categoriasVisibles(Contenido contenido) =>
      filtro.categoriasVisibles(contenido.categorias, contenido.cache[null]);
  List<StreamItem> itemsVisibles(Contenido contenido) =>
      filtro.itemsVisibles(contenido.items, contenido.categorias);
  bool progresoVisible(Progreso progreso) {
    if (filtro.nombreAdulto(progreso.titulo) ||
        filtro.nombreAdulto(progreso.serieNombre ?? '')) {
      return false;
    }
    final contenido = progreso.tipo == TipoProgreso.pelicula
        ? peliculas
        : series;
    final id = progreso.tipo == TipoProgreso.pelicula
        ? progreso.id
        : progreso.serieId;
    for (final item in contenido.cache[null] ?? const <StreamItem>[]) {
      if (item.id == id) {
        return filtro.permiteItem(
          item,
          filtro.categoriasOcultas(contenido.categorias),
        );
      }
    }
    return true;
  }

  void consumirAvisoLista() => avisoLista = null;
  void consumirAvisoSesion() => avisoSesion = null;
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
    _cambioLista++;
    _temporizadorLatido?.cancel();
    sesionEquipo.dejarDeEscuchar();
    _avisoPendiente = null;
    _sesionTomada = false;
    conflictoEquipo = null;
    avisoSesion = null;
    pantalla = Pantalla.cargando;
    notifyListeners();
    try {
      await sesionEquipo.detener();
    } catch (_) {
      // El cierre local debe funcionar aun sin internet.
    }
    _limpiarContenido();
    historial.cerrar();
    acceso = null;
    avisoActualizacion = null;
    ultimaRevisionActualizacion = null;
    rechazo = null;
    listaElegidaId = null;
    listasSinRespuesta.clear();
    _listasPersonales = [];
    _usuarioListasPersonales = null;
    seccion = 0;
    try {
      await supabase.salir();
    } catch (_) {
      // La sesión local se presenta como cerrada aun sin conexión.
    }
    await _mostrarLogin();
  }

  Future<void> validar({
    bool silencioso = false,
    bool alReanudar = false,
  }) async {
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
        final listasAnteriores = listas;
        final listaAnterior = listaEnUsoId;
        acceso = resultado;
        if (_primerPlano) {
          sesionEquipo.escucharDesplazamientos(_alRecibirDesplazamiento);
        }
        if (!alReanudar &&
            !await _iniciarSesionSiHaceFalta(solicitud, forzar: true)) {
          return;
        }
        if (solicitud != _validacion) return;
        final usuarioId = supabase.client.auth.currentUser?.id;
        if (usuarioId != _usuarioListasPersonales) {
          _listasPersonales = [];
          _usuarioListasPersonales = usuarioId;
        }
        if (usuarioId != null) {
          try {
            _listasPersonales = await listasPersonales.cargar(usuarioId);
          } catch (_) {
            avisoLista =
                'No se pudieron leer tus listas personales en este equipo.';
          }
          if (solicitud != _validacion) return;
        }
        final disponibles = listas;
        if (listaElegidaId == null) {
          try {
            final prefs = await SharedPreferences.getInstance();
            listaElegidaId = prefs.getInt('lista_elegida_$usuario');
          } catch (_) {}
          if (solicitud != _validacion) return;
        }
        if (!disponibles.any((e) => e.id == listaElegidaId)) {
          listaElegidaId = disponibles.first.id;
          unawaited(_guardarListaElegida());
        }
        final vigente = disponibles.where((e) => e.id == listaAnterior);
        final sigueDisponible = vigente.isNotEmpty;
        final credencialesCambiaron =
            sigueDisponible &&
            xtream?.credenciales != vigente.first.credenciales;
        if (xtream == null || !sigueDisponible || credencialesCambiaron) {
          final indiceAnterior = listasAnteriores.indexWhere(
            (e) => e.id == listaAnterior,
          );
          final indice = listaAnterior != null && !sigueDisponible
              ? (indiceAnterior < 0 ? 0 : indiceAnterior) % disponibles.length
              : credencialesCambiaron
              ? disponibles.indexWhere((e) => e.id == listaAnterior)
              : disponibles.indexWhere((e) => e.id == listaElegidaId);
          final id = disponibles[indice < 0 ? 0 : indice].id;
          await _activarLista(
            id,
            avisoCambio: listaAnterior != null && !sigueDisponible,
          );
          if (solicitud != _validacion) return;
        } else {
          _ajustarCategoriasAlFiltro();
          pantalla = Pantalla.inicio;
          notifyListeners();
        }
        if (pantalla == Pantalla.inicio) unawaited(revisarActualizacion());
      } else if (resultado is Rechazo) {
        _temporizadorLatido?.cancel();
        sesionEquipo.dejarDeEscuchar();
        _avisoPendiente = null;
        _sesionTomada = false;
        listasSinRespuesta.clear();
        _listasPersonales = [];
        _usuarioListasPersonales = null;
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
    _cambioLista++;
    _temporizadorLatido?.cancel();
    sesionEquipo.dejarDeEscuchar();
    _avisoPendiente = null;
    _sesionTomada = false;
    conflictoEquipo = null;
    _limpiarContenido();
    historial.cerrar();
    acceso = null;
    avisoActualizacion = null;
    ultimaRevisionActualizacion = null;
    rechazo = null;
    listaElegidaId = null;
    listasSinRespuesta.clear();
    _listasPersonales = [];
    _usuarioListasPersonales = null;
    try {
      await supabase.salir();
    } catch (_) {}
    await _mostrarLogin('Tu sesión expiró. Vuelve a ingresar.');
  }

  void alPausar() {
    _primerPlano = false;
    _temporizadorLatido?.cancel();
    sesionEquipo.dejarDeEscuchar();
    _avisoPendiente = null;
  }

  void alReanudar() {
    _primerPlano = true;
    if (acceso != null && supabase.tieneSesion) {
      sesionEquipo.escucharDesplazamientos(_alRecibirDesplazamiento);
    }
    _programarLatido();
    unawaited(_revalidarAlReanudar());
  }

  Future<void> _revalidarAlReanudar() async {
    if (pantalla == Pantalla.inicio && !await _latido(null)) return;
    if (!_primerPlano) return;
    final ultima = ultimaValidacion;
    if ((pantalla == Pantalla.inicio || pantalla == Pantalla.bloqueado) &&
        (ultima == null ||
            DateTime.now().difference(ultima) > const Duration(seconds: 20))) {
      await validar(silencioso: true, alReanudar: true);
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

  void _programarLatido() {
    _temporizadorLatido?.cancel();
    if (!_primerPlano || acceso == null) return;
    _temporizadorLatido = Timer.periodic(const Duration(minutes: 10), (_) {
      if (pantalla != Pantalla.inicio) return;
      unawaited(_latido(null));
    });
  }

  Future<bool> _iniciarSesionSiHaceFalta(
    int validacion, {
    bool forzar = false,
  }) async {
    if (_sesionTomada) {
      _programarLatido();
      return true;
    }
    if (forzar) _inicioForzadoEnCurso = true;
    try {
      final respuesta = await sesionEquipo.iniciar(forzar: forzar);
      if (validacion != _validacion) return false;
      if (respuesta.ok) {
        _sesionTomada = true;
        conflictoEquipo = null;
        if (forzar) {
          unawaited(sesionEquipo.avisarDesplazamiento());
          if (respuesta.desplazados > 0) {
            avisoSesion = 'Se cerró tu sesión en el otro equipo';
          }
        }
        _programarLatido();
        return true;
      }
      if (respuesta.motivo == 'en_uso') {
        _temporizadorLatido?.cancel();
        error = null;
        conflictoEquipo = respuesta;
        pantalla = Pantalla.cuentaEnUso;
        notifyListeners();
        return false;
      }
      if (respuesta.motivo == 'sin_acceso' ||
          respuesta.motivo == 'sin_cuenta') {
        await _revalidarPorSesion();
        return false;
      }
    } catch (_) {
      // Sin conexión no se bloquea el contenido.
    } finally {
      if (forzar) {
        _inicioForzadoEnCurso = false;
        _procesarAvisoPendiente();
      }
    }
    if (validacion != _validacion) return false;
    _programarLatido();
    return true;
  }

  Future<void> _revalidarPorSesion() async {
    try {
      final resultado = await supabase.validar();
      if (resultado is Rechazo) {
        _temporizadorLatido?.cancel();
        sesionEquipo.dejarDeEscuchar();
        _sesionTomada = false;
        _limpiarContenido();
        acceso = null;
        rechazo = resultado;
        pantalla = Pantalla.bloqueado;
        notifyListeners();
      } else {
        error = 'No se pudo confirmar el acceso. Inténtalo otra vez.';
        pantalla = Pantalla.error;
        notifyListeners();
      }
    } catch (_) {
      // Se conserva la pantalla actual hasta la siguiente revalidación.
    }
  }

  Future<bool> _latido(String? contenido) async {
    if (pantalla != Pantalla.inicio) return false;
    final validacion = _validacion;
    try {
      final respuesta = await sesionEquipo.latido(contenido);
      if (validacion != _validacion || pantalla != Pantalla.inicio) {
        return false;
      }
      if (respuesta.ok) {
        _sesionTomada = true;
        return true;
      }
      if (respuesta.motivo == 'desplazado') {
        _mostrarDesplazamiento(respuesta);
        return false;
      }
      if (respuesta.motivo == 'sin_acceso' ||
          respuesta.motivo == 'sin_cuenta') {
        await _revalidarPorSesion();
        return false;
      }
    } catch (_) {
      // Un error de red no impide abrir ni continuar la reproducción.
      return validacion == _validacion && pantalla == Pantalla.inicio;
    }
    return true;
  }

  void _alRecibirDesplazamiento(Map<String, dynamic> payload) {
    if (!_primerPlano || acceso == null) return;
    if (_inicioForzadoEnCurso) {
      _avisoPendiente = payload;
      return;
    }
    if (pantalla == Pantalla.cuentaEnUso ||
        pantalla == Pantalla.bloqueado ||
        pantalla == Pantalla.login) {
      return;
    }
    unawaited(_confirmarDesplazamiento(payload));
  }

  void _procesarAvisoPendiente() {
    final payload = _avisoPendiente;
    _avisoPendiente = null;
    if (payload != null) _alRecibirDesplazamiento(payload);
  }

  Future<void> _confirmarDesplazamiento(Map<String, dynamic> payload) async {
    final validacion = _validacion;
    try {
      final respuesta = await sesionEquipo.confirmarAviso(payload);
      if (validacion != _validacion ||
          !_primerPlano ||
          acceso == null ||
          pantalla == Pantalla.cuentaEnUso ||
          pantalla == Pantalla.bloqueado ||
          pantalla == Pantalla.login) {
        return;
      }
      if (respuesta?.motivo == 'desplazado') {
        _mostrarDesplazamiento(respuesta!);
      }
    } catch (_) {
      // Si Realtime o la comprobación fallan, los latidos siguen activos.
    }
  }

  void _mostrarDesplazamiento(RespuestaSesionEquipo respuesta) {
    // Una validación o carga anterior no debe volver a mostrar Inicio.
    _validacion++;
    _cambioLista++;
    _temporizadorLatido?.cancel();
    _sesionTomada = false;
    error = null;
    conflictoEquipo = respuesta;
    pantalla = Pantalla.cuentaEnUso;
    notifyListeners();
  }

  Future<bool> antesDeReproducir(String nombre) async {
    if (!_sesionTomada && !await _iniciarSesionSiHaceFalta(_validacion)) {
      return false;
    }
    if (pantalla != Pantalla.inicio) return false;
    return _latido(nombre);
  }

  Future<void> usarAqui() async {
    if (tomandoControl) return;
    final validacion = _validacion;
    tomandoControl = true;
    _inicioForzadoEnCurso = true;
    error = null;
    notifyListeners();
    try {
      if (_primerPlano) {
        sesionEquipo.escucharDesplazamientos(_alRecibirDesplazamiento);
      }
      final respuesta = await sesionEquipo.iniciar(forzar: true);
      if (validacion != _validacion) return;
      if (respuesta.ok) {
        _sesionTomada = true;
        conflictoEquipo = null;
        unawaited(sesionEquipo.avisarDesplazamiento());
        if (respuesta.desplazados > 0) {
          avisoSesion = 'Se cerró tu sesión en el otro equipo';
        }
        _programarLatido();
        if (xtream == null) {
          await _activarLista(listaElegidaId ?? listas.first.id);
        } else {
          pantalla = Pantalla.inicio;
        }
      } else if (respuesta.motivo == 'sin_acceso' ||
          respuesta.motivo == 'sin_cuenta') {
        await _revalidarPorSesion();
      } else {
        conflictoEquipo = respuesta;
        error = 'No se pudo usar la cuenta aquí. Inténtalo otra vez.';
      }
    } catch (_) {
      error = 'No se pudo conectar. Revisa tu internet e inténtalo otra vez.';
    } finally {
      _inicioForzadoEnCurso = false;
      _procesarAvisoPendiente();
      tomandoControl = false;
      notifyListeners();
    }
  }

  Future<void> _guardarListaElegida() async {
    final id = listaElegidaId;
    if (id == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('lista_elegida_$usuario', id);
    } catch (_) {}
  }

  Future<void> agregarListaPersonal(
    String url,
    String usuario,
    String password,
  ) async {
    final usuarioId = supabase.client.auth.currentUser?.id;
    if (usuarioId == null || acceso == null) {
      throw const FormatException('Inicia sesión para agregar una lista.');
    }
    final credenciales = ListasPersonalesService.validarCredenciales(
      url,
      usuario,
      password,
    );
    if (listas.any((e) => e.credenciales == credenciales)) {
      throw const FormatException('Esta lista ya está disponible.');
    }
    final solicitud = _validacion;
    final api = XtreamService(credenciales);
    try {
      await api.verificar();
    } catch (_) {
      throw const FormatException(
        'No se pudo conectar con la lista. Revisa la URL, usuario y contraseña.',
      );
    } finally {
      api.cerrar();
    }
    if (solicitud != _validacion ||
        supabase.client.auth.currentUser?.id != usuarioId) {
      return;
    }
    late final List<ListaXtream> nuevas;
    try {
      nuevas = await listasPersonales.agregar(usuarioId, credenciales);
    } on FormatException {
      rethrow;
    } catch (_) {
      throw const FormatException(
        'No se pudo guardar la lista en este equipo.',
      );
    }
    if (solicitud != _validacion ||
        supabase.client.auth.currentUser?.id != usuarioId) {
      return;
    }
    _listasPersonales = nuevas;
    listaElegidaId = _listasPersonales.last.id;
    unawaited(_guardarListaElegida());
    await _activarLista(listaElegidaId!);
  }

  Future<void> eliminarListaPersonal(int id) async {
    final usuarioId = supabase.client.auth.currentUser?.id;
    if (usuarioId == null || acceso == null || id >= 0) return;
    final solicitud = _validacion;
    try {
      final nuevas = await listasPersonales.eliminar(usuarioId, id);
      if (solicitud != _validacion ||
          supabase.client.auth.currentUser?.id != usuarioId) {
        return;
      }
      _listasPersonales = nuevas;
    } catch (_) {
      throw const FormatException('No se pudo quitar la lista de este equipo.');
    }
    final enUso = listaEnUsoId == id;
    _catalogos.remove(id)?.limpiar();
    if (listaElegidaId == id || enUso) {
      listaElegidaId = listas.first.id;
      unawaited(_guardarListaElegida());
    }
    if (enUso) {
      await _activarLista(listaElegidaId!);
    } else {
      notifyListeners();
    }
  }

  Future<void> elegirLista(int id) async {
    if (!listas.any((e) => e.id == id)) return;
    listaElegidaId = id;
    unawaited(_guardarListaElegida());
    await _activarLista(id);
  }

  Future<void> _activarLista(
    int id, {
    bool avisoCambio = false,
    bool forzarRecarga = false,
  }) async {
    final disponibles = listas;
    if (disponibles.isEmpty) return;
    final inicial = disponibles.indexWhere((e) => e.id == id);
    if (inicial < 0) return;
    final cambio = ++_cambioLista;
    pantalla = Pantalla.cargando;
    notifyListeners();
    for (var intento = 0; intento < disponibles.length; intento++) {
      final indice = (inicial + intento) % disponibles.length;
      final lista = disponibles[indice];
      final api = XtreamService(lista.credenciales);
      try {
        await api.verificar();
        if (cambio != _cambioLista) {
          api.cerrar();
          return;
        }
        listasSinRespuesta.remove(lista.id);
        final credencialesCambiaron =
            listaEnUsoId == lista.id &&
            xtream?.credenciales != api.credenciales;
        xtream?.cerrar();
        xtream = api;
        listaEnUsoId = lista.id;
        final catalogos = _catalogos.putIfAbsent(lista.id, _Catalogos.new);
        if (credencialesCambiaron || forzarRecarga) {
          catalogos.limpiar();
        } else {
          catalogos.limpiar(borrarCache: false);
        }
        final usuarioId = supabase.client.auth.currentUser?.id;
        if (usuarioId != null) {
          unawaited(historial.abrir(usuarioId, api.credenciales));
        }
        if (intento > 0) {
          avisoLista =
              'Lista ${inicial + 1} no responde. Usando Lista ${indice + 1}.';
        } else if (avisoCambio) {
          avisoLista =
              'La lista anterior ya no está disponible. Usando Lista ${indice + 1}.';
        }
        pantalla = Pantalla.inicio;
        notifyListeners();
        unawaited(cargarCategorias(false));
        unawaited(cargarCategorias(true));
        unawaited(cargarCategoriasSeries());
        return;
      } catch (_) {
        api.cerrar();
        listasSinRespuesta.add(lista.id);
        notifyListeners();
      }
    }
    if (cambio != _cambioLista) return;
    xtream?.cerrar();
    xtream = null;
    listaEnUsoId = null;
    pantalla = Pantalla.sinListas;
    notifyListeners();
  }

  void _ajustarCategoriasAlFiltro() {
    for (final contenido in [canales, peliculas, series]) {
      final visibles = categoriasVisibles(contenido);
      if (contenido.seleccion != null &&
          !visibles.any((e) => e.id == contenido.seleccion)) {
        _seleccionarDesdeCache(
          contenido,
          visibles.isEmpty ? null : visibles.first.id,
        );
      }
    }
  }

  void _limpiarContenido() {
    _cambioLista++;
    avisoLista = null;
    xtream?.cerrar();
    xtream = null;
    listaEnUsoId = null;
    for (final catalogos in _catalogos.values) {
      catalogos.limpiar();
    }
    _catalogos.clear();
    _vacios.limpiar();
    notifyListeners();
  }

  void _seleccionarDesdeCache(Contenido contenido, String? id) {
    contenido.seleccion = id;
    contenido.error = null;
    final todos = contenido.cache[null] ?? const <StreamItem>[];
    contenido.items = id == null
        ? todos
        : contenido.cache.putIfAbsent(
            id,
            () => todos.where((item) => item.categoriaId == id).toList(),
          );
    contenido.cargando = false;
    notifyListeners();
  }

  Future<void> _cargarCatalogo(
    Contenido contenido,
    Future<List<Categoria>> Function() leerCategorias,
    Future<List<StreamItem>> Function() leerItems,
  ) async {
    final api = xtream;
    if (api == null) return;
    contenido.cargandoCategorias = true;
    contenido.error = null;
    final solicitud = ++contenido.solicitud;
    notifyListeners();
    try {
      final categorias = contenido.categoriasCache ?? await leerCategorias();
      final todos = contenido.cache[null] ?? await leerItems();
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.categoriasCache = categorias;
      contenido.cache[null] = todos;
      contenido.categorias = categorias;
      contenido.cargandoCategorias = false;
      final visibles = categoriasVisibles(contenido);
      _seleccionarDesdeCache(
        contenido,
        visibles.isEmpty ? null : visibles.first.id,
      );
    } catch (_) {
      if (api != xtream || solicitud != contenido.solicitud) return;
      contenido.cargandoCategorias = false;
      contenido.error = 'No se pudo conectar con la lista. Revisa tu internet.';
      notifyListeners();
    }
  }

  Future<void> cargarCategorias(bool esPelicula) async {
    final api = xtream;
    if (api == null) return;
    await _cargarCatalogo(
      esPelicula ? peliculas : canales,
      () => api.categorias(esPelicula),
      () => api.items(esPelicula, null),
    );
  }

  Future<void> seleccionarCategoria(bool esPelicula, String? id) async {
    _seleccionarDesdeCache(esPelicula ? peliculas : canales, id);
  }

  Future<void> cargarCategoriasSeries() async {
    final api = xtream;
    if (api == null) return;
    await _cargarCatalogo(series, api.categoriasSeries, () => api.series(null));
  }

  Future<void> seleccionarCategoriaSerie(String? id) async {
    _seleccionarDesdeCache(series, id);
  }

  Future<void> recargar() async {
    final id = listaElegidaId ?? listaEnUsoId;
    if (id == null) return;
    await _activarLista(id, forzarRecarga: true);
  }

  void cambiarSeccion(int value) {
    seccion = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _temporizadorLatido?.cancel();
    sesionEquipo.dejarDeEscuchar();
    historial.removeListener(notifyListeners);
    historial.dispose();
    xtream?.cerrar();
    super.dispose();
  }
}
