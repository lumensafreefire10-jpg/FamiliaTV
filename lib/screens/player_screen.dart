import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:window_manager/window_manager.dart';
import '../app_state.dart';
import '../models.dart';
import '../services/plataforma.dart';
import '../services/fuente_lista.dart';
import '../services/historial_service.dart';
import '../theme.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({
    super.key,
    required this.item,
    required this.esPelicula,
    required this.api,
    required this.app,
    this.episodio,
  });
  final StreamItem item;
  final bool esPelicula;
  final FuenteLista api;
  final AppState app;
  final Episodio? episodio;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen>
    with WidgetsBindingObserver {
  late final Player player = Player();
  late final VideoController video = VideoController(player);
  StreamSubscription<String>? errores;
  StreamSubscription<Duration>? posiciones;
  StreamSubscription<bool>? reproduccion;
  Timer? ocultarControles;
  bool controlesVisibles = true;
  double? arrastreMs;
  bool intentoAlternativo = false;
  bool cerrando = false;
  bool errorFinal = false;
  String formato = 'm3u8';
  String? formatoPelicula;
  late final List<String> formatosPeliculaPendientes;
  String? aviso;
  double volumen = 100;
  int ultimaPosicionGuardada = 0;
  bool reanudacionPreparada = false;
  int _apertura = 0;
  int? _protegerHastaMs;
  Progreso? _progresoInicial;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.app.addListener(_verificarAcceso);
    formato = widget.api.formatoEnVivo;
    // Las listas M3U se reproducen con la URL tal cual, sin otros formatos.
    formatosPeliculaPendientes = widget.api.reintentaFormatos
        ? [
            'm3u8',
            'ts',
          ].where((valor) => valor != widget.item.extension).toList()
        : <String>[];
    errores = player.stream.error.listen((_) => _fallo());
    reproduccion = player.stream.playing.listen((reproduciendo) {
      if (!mounted) return;
      if (reproduciendo) {
        _programarOcultar();
      } else {
        if (widget.esPelicula && reanudacionPreparada) {
          unawaited(_guardar(player.state.position));
        }
        _mostrarControles();
      }
    });
    if (widget.esPelicula) {
      posiciones = player.stream.position.listen((posicion) {
        final ms = posicion.inMilliseconds;
        if (reanudacionPreparada &&
            ms >= 10000 &&
            (ms - ultimaPosicionGuardada).abs() >= 5000) {
          ultimaPosicionGuardada = ms;
          unawaited(_guardar(posicion));
        }
      });
    }
    _iniciar();
  }

  Future<void> _iniciar() async {
    try {
      await Plataforma.entrarReproductor();
      await WakelockPlus.enable();
      if (!mounted) return;
      if (widget.esPelicula) {
        await widget.app.historial.listo;
        if (!mounted || cerrando) return;
        _progresoInicial = widget.app.historial.buscar(
          widget.episodio == null
              ? TipoProgreso.pelicula
              : TipoProgreso.episodio,
          widget.episodio?.id ?? widget.item.id,
        );
      }
      final apertura = await _abrir();
      await _terminarReanudacion(
        _progresoInicial == null
            ? null
            : Duration(milliseconds: _progresoInicial!.posicionMs),
        apertura,
      );
    } catch (_) {
      _fallo();
    }
  }

  Future<int> _abrir() async {
    final apertura = ++_apertura;
    final url = widget.episodio != null
        ? widget.api.urlEpisodio(widget.episodio!)
        : widget.esPelicula
        ? widget.api.urlPelicula(widget.item, formato: formatoPelicula)
        : widget.api.urlCanal(widget.item, formato);
    await player.open(Media(url), play: true);
    return apertura;
  }

  Future<void> _terminarReanudacion(Duration? destino, int apertura) async {
    if (!widget.esPelicula) return;
    if (destino != null && destino >= const Duration(seconds: 10)) {
      final restaurado = await _restaurarPosicion(destino, apertura);
      if (!mounted || cerrando || apertura != _apertura) return;
      _protegerHastaMs = restaurado ? null : destino.inMilliseconds;
    } else {
      _protegerHastaMs = null;
    }
    if (!mounted || cerrando || apertura != _apertura) return;
    setState(() => reanudacionPreparada = true);
    _mostrarControles();
  }

  Future<bool> _restaurarPosicion(Duration destino, int apertura) async {
    // player.open termina antes de que mpv haya cargado el archivo.
    for (var i = 0; i < 60; i++) {
      if (!mounted || cerrando || apertura != _apertura) return false;
      if (player.state.duration > Duration.zero ||
          player.state.position >= const Duration(seconds: 1)) {
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    for (var intento = 0; intento < 2; intento++) {
      if (!mounted || cerrando || apertura != _apertura) return false;
      try {
        await player.seek(destino);
      } catch (_) {
        // Se reintenta una vez si el archivo seguía cargando.
      }
      for (var i = 0; i < 25; i++) {
        if (!mounted || cerrando || apertura != _apertura) return false;
        final diferencia =
            (player.state.position.inMilliseconds - destino.inMilliseconds)
                .abs();
        if (diferencia <= 12000) return true;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
    return false;
  }

  Future<void> _guardar(Duration posicion) async {
    if (!widget.esPelicula ||
        !reanudacionPreparada ||
        widget.app.xtream != widget.api) {
      return;
    }
    final protegido = _protegerHastaMs;
    if (protegido != null && posicion.inMilliseconds < protegido - 12000) {
      return;
    }
    _protegerHastaMs = null;
    final episodio = widget.episodio;
    final item = widget.item;
    final duracion = player.state.duration;
    await widget.app.historial.guardar(
      Progreso(
        tipo: episodio == null ? TipoProgreso.pelicula : TipoProgreso.episodio,
        id: episodio?.id ?? item.id,
        titulo: episodio?.titulo ?? item.nombre,
        extension: episodio?.extension ?? item.extension,
        posicionMs: posicion.inMilliseconds,
        duracionMs: duracion.inMilliseconds,
        actualizadoMs: DateTime.now().millisecondsSinceEpoch,
        imagen: episodio == null ? item.imagen : item.imagen ?? episodio.imagen,
        serieId: episodio == null ? null : item.id,
        serieNombre: episodio == null ? null : item.nombre,
        temporada: episodio?.temporada,
        numero: episodio?.numero,
      ),
      widget.api.credenciales,
    );
  }

  Future<void> _saltar(int segundos) async {
    if (!widget.esPelicula || !reanudacionPreparada) return;
    _protegerHastaMs = null;
    _mostrarControles();
    var destino = player.state.position + Duration(seconds: segundos);
    if (destino.isNegative) destino = Duration.zero;
    final duracion = player.state.duration;
    if (duracion > Duration.zero && destino > duracion) destino = duracion;
    await player.seek(destino);
  }

  void _programarOcultar() {
    ocultarControles?.cancel();
    if (!player.state.playing || arrastreMs != null) return;
    ocultarControles = Timer(const Duration(seconds: 4), () {
      if (mounted) setState(() => controlesVisibles = false);
    });
  }

  void _mostrarControles() {
    if (!mounted) return;
    setState(() => controlesVisibles = true);
    _programarOcultar();
  }

  void _alternarControles() {
    if (controlesVisibles) {
      ocultarControles?.cancel();
      setState(() => controlesVisibles = false);
    } else {
      _mostrarControles();
    }
  }

  String _tiempo(Duration valor) {
    final horas = valor.inHours;
    final minutos = valor.inMinutes.remainder(60).toString().padLeft(2, '0');
    final segundos = valor.inSeconds.remainder(60).toString().padLeft(2, '0');
    return horas > 0 ? '$horas:$minutos:$segundos' : '$minutos:$segundos';
  }

  Future<void> _fallo() async {
    if (!mounted || cerrando || errorFinal) return;
    if (!widget.esPelicula &&
        !intentoAlternativo &&
        widget.api.reintentaFormatos) {
      intentoAlternativo = true;
      formato = formato == 'm3u8' ? 'ts' : 'm3u8';
      setState(() => aviso = 'Probando otro formato de reproducción…');
      try {
        await _abrir();
        if (mounted) setState(() => aviso = null);
      } catch (_) {
        _fallo();
      }
      return;
    }
    if (widget.esPelicula &&
        widget.episodio == null &&
        formatosPeliculaPendientes.isNotEmpty) {
      final posicionActual = player.state.position;
      final guardado = widget.app.historial.buscar(
        TipoProgreso.pelicula,
        widget.item.id,
      );
      final destino = posicionActual >= const Duration(seconds: 10)
          ? posicionActual
          : Duration(
              milliseconds:
                  guardado?.posicionMs ?? _progresoInicial?.posicionMs ?? 0,
            );
      formatoPelicula = formatosPeliculaPendientes.removeAt(0);
      setState(() {
        aviso = 'Probando otro formato de reproducción…';
        reanudacionPreparada = false;
      });
      try {
        final apertura = await _abrir();
        await _terminarReanudacion(destino, apertura);
        if (mounted && apertura == _apertura) setState(() => aviso = null);
      } catch (_) {
        _fallo();
      }
      return;
    }
    if (widget.app.listas.length > 1) {
      setState(() {
        errorFinal = true;
        aviso = null;
      });
      unawaited(player.stop());
      return;
    }
    cerrando = true;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('No se pudo reproducir ${widget.item.nombre}.')),
      );
      Navigator.of(context).pop();
    }
  }

  void _verificarAcceso() {
    if (!mounted || cerrando) return;
    if (widget.app.pantalla == Pantalla.bloqueado ||
        widget.app.pantalla == Pantalla.cuentaEnUso ||
        widget.app.pantalla == Pantalla.sinListas ||
        widget.app.pantalla == Pantalla.login ||
        widget.app.xtream != widget.api) {
      cerrando = true;
      unawaited(player.stop());
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed &&
        widget.esPelicula &&
        reanudacionPreparada) {
      unawaited(_guardar(player.state.position));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.app.removeListener(_verificarAcceso);
    if (widget.esPelicula) unawaited(_guardar(player.state.position));
    unawaited(errores?.cancel());
    unawaited(posiciones?.cancel());
    unawaited(reproduccion?.cancel());
    ocultarControles?.cancel();
    unawaited(player.dispose());
    unawaited(WakelockPlus.disable());
    unawaited(Plataforma.salirReproductor());
    super.dispose();
  }

  KeyEventResult _tecla(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.space ||
        key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.mediaPlayPause) {
      _mostrarControles();
      unawaited(player.playOrPause());
    } else if (key == LogicalKeyboardKey.keyF) {
      unawaited(Plataforma.alternarPantallaCompleta());
    } else if (key == LogicalKeyboardKey.escape) {
      unawaited(() async {
        if (Platform.isWindows && await windowManager.isFullScreen()) {
          await windowManager.setFullScreen(false);
        } else if (mounted) {
          Navigator.of(context).pop();
        }
      }());
    } else if (widget.esPelicula && key == LogicalKeyboardKey.arrowLeft) {
      unawaited(_saltar(-10));
    } else if (widget.esPelicula && key == LogicalKeyboardKey.arrowRight) {
      unawaited(_saltar(10));
    } else if (key == LogicalKeyboardKey.arrowUp) {
      _mostrarControles();
      volumen = (volumen + 10).clamp(0, 100);
      unawaited(player.setVolume(volumen));
    } else if (key == LogicalKeyboardKey.arrowDown) {
      _mostrarControles();
      volumen = (volumen - 10).clamp(0, 100);
      unawaited(player.setVolume(volumen));
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    body: Focus(
      autofocus: true,
      onKeyEvent: _tecla,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final lado = constraints.biggest.shortestSide;
          final tamano = (lado * .18).clamp(52.0, 82.0);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _alternarControles,
            onDoubleTap: Plataforma.alternarPantallaCompleta,
            child: MouseRegion(
              onHover: (_) => _mostrarControles(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Video(controller: video, controls: NoVideoControls),
                  StreamBuilder<bool>(
                    stream: player.stream.buffering,
                    initialData: player.state.buffering,
                    builder: (context, snapshot) => snapshot.data == true
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: Colors.white,
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                  IgnorePointer(
                    ignoring: !controlesVisibles,
                    child: AnimatedOpacity(
                      opacity: controlesVisibles ? 1 : 0,
                      duration: const Duration(milliseconds: 220),
                      child: ColoredBox(
                        color: Colors.black.withValues(alpha: .32),
                        child: Stack(
                          children: [
                            Center(
                              child: StreamBuilder<bool>(
                                stream: player.stream.playing,
                                initialData: player.state.playing,
                                builder: (context, snapshot) => Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (widget.esPelicula) ...[
                                      _control(
                                        Icons.replay_10,
                                        'Retroceder 10 segundos',
                                        tamano,
                                        reanudacionPreparada
                                            ? () => unawaited(_saltar(-10))
                                            : null,
                                      ),
                                      SizedBox(width: tamano * .42),
                                    ],
                                    _control(
                                      snapshot.data == true
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      snapshot.data == true
                                          ? 'Pausar'
                                          : 'Reproducir',
                                      tamano * 1.16,
                                      () {
                                        _mostrarControles();
                                        unawaited(player.playOrPause());
                                      },
                                      principal: true,
                                    ),
                                    if (widget.esPelicula) ...[
                                      SizedBox(width: tamano * .42),
                                      _control(
                                        Icons.forward_10,
                                        'Adelantar 10 segundos',
                                        tamano,
                                        reanudacionPreparada
                                            ? () => unawaited(_saltar(10))
                                            : null,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                            Positioned(
                              top: 8,
                              left: 12,
                              child: SafeArea(
                                child: IconButton.filledTonal(
                                  tooltip: 'Volver',
                                  onPressed: () => Navigator.of(context).pop(),
                                  icon: const Icon(Icons.arrow_back),
                                ),
                              ),
                            ),
                            if (widget.esPelicula && reanudacionPreparada)
                              Positioned(
                                left: 16,
                                right: 16,
                                bottom: 6,
                                child: SafeArea(
                                  top: false,
                                  child: _barraProgreso(),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (aviso != null)
                    Positioned(
                      top: 24,
                      left: 24,
                      right: 24,
                      child: Center(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: Paleta.tarjeta,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Text(aviso!),
                          ),
                        ),
                      ),
                    ),
                  if (errorFinal)
                    ColoredBox(
                      color: Colors.black87,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'No se pudo reproducir ${widget.item.nombre}.',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 20),
                              ),
                              const SizedBox(height: 18),
                              FilledButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text('Volver'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    ),
  );

  Widget _control(
    IconData icono,
    String descripcion,
    double tamano,
    VoidCallback? accion, {
    bool principal = false,
  }) => SizedBox.square(
    dimension: tamano,
    child: IconButton.filledTonal(
      tooltip: descripcion,
      onPressed: accion,
      iconSize: tamano * .48,
      style: IconButton.styleFrom(
        backgroundColor: principal
            ? Paleta.texto
            : Colors.black.withValues(alpha: .62),
        foregroundColor: principal ? Paleta.fondo : Colors.white,
        disabledBackgroundColor: Colors.black.withValues(alpha: .3),
        shape: const CircleBorder(),
      ),
      icon: Icon(icono),
    ),
  );

  Widget _barraProgreso() => StreamBuilder<Duration>(
    stream: player.stream.duration,
    initialData: player.state.duration,
    builder: (context, duracionSnapshot) {
      final duracion = duracionSnapshot.data ?? Duration.zero;
      return StreamBuilder<Duration>(
        stream: player.stream.position,
        initialData: player.state.position,
        builder: (context, posicionSnapshot) {
          final posicion = posicionSnapshot.data ?? Duration.zero;
          final maximo = duracion.inMilliseconds.toDouble();
          final valor = (arrastreMs ?? posicion.inMilliseconds.toDouble())
              .clamp(0.0, maximo > 0 ? maximo : 1.0);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.episodio?.titulo ?? widget.item.nombre,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Row(
                children: [
                  Text(_tiempo(Duration(milliseconds: valor.round()))),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 3,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                      ),
                      child: Slider(
                        value: valor,
                        min: 0,
                        max: maximo > 0 ? maximo : 1,
                        activeColor: Paleta.turquesa,
                        onChanged: maximo <= 0
                            ? null
                            : (nuevo) {
                                ocultarControles?.cancel();
                                setState(() => arrastreMs = nuevo);
                              },
                        onChangeEnd: maximo <= 0
                            ? null
                            : (nuevo) {
                                _protegerHastaMs = null;
                                setState(() => arrastreMs = null);
                                unawaited(
                                  player.seek(
                                    Duration(milliseconds: nuevo.round()),
                                  ),
                                );
                                _programarOcultar();
                              },
                      ),
                    ),
                  ),
                  Text(_tiempo(duracion)),
                ],
              ),
            ],
          );
        },
      );
    },
  );
}
