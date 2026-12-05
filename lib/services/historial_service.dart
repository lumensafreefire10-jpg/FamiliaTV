import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models.dart';

enum TipoProgreso { pelicula, episodio }

class Progreso {
  const Progreso({
    required this.tipo,
    required this.id,
    required this.titulo,
    required this.extension,
    required this.posicionMs,
    required this.duracionMs,
    required this.actualizadoMs,
    this.imagen,
    this.serieId,
    this.serieNombre,
    this.temporada,
    this.numero,
  });

  final TipoProgreso tipo;
  final String id;
  final String titulo;
  final String extension;
  final int posicionMs;
  final int duracionMs;
  final int actualizadoMs;
  final String? imagen;
  final String? serieId;
  final String? serieNombre;
  final int? temporada;
  final int? numero;

  String get clave => '${tipo.name}:$id';
  double get fraccion =>
      duracionMs <= 0 ? 0 : (posicionMs / duracionMs).clamp(0, 1);
  Duration get restante =>
      Duration(milliseconds: (duracionMs - posicionMs).clamp(0, duracionMs));

  Map<String, dynamic> toJson() => {
    'tipo': tipo.name,
    'id': id,
    'titulo': titulo,
    'extension': extension,
    'posicionMs': posicionMs,
    'duracionMs': duracionMs,
    'actualizadoMs': actualizadoMs,
    'imagen': imagen,
    'serieId': serieId,
    'serieNombre': serieNombre,
    'temporada': temporada,
    'numero': numero,
  };

  factory Progreso.fromJson(Map<String, dynamic> json) => Progreso(
    tipo: json['tipo'] == 'episodio'
        ? TipoProgreso.episodio
        : TipoProgreso.pelicula,
    id: texto(json['id']),
    titulo: texto(json['titulo']),
    extension: texto(json['extension']).isEmpty
        ? 'mp4'
        : texto(json['extension']),
    posicionMs: int.tryParse(texto(json['posicionMs'])) ?? 0,
    duracionMs: int.tryParse(texto(json['duracionMs'])) ?? 0,
    actualizadoMs: int.tryParse(texto(json['actualizadoMs'])) ?? 0,
    imagen: json['imagen'] is String ? json['imagen'] as String : null,
    serieId: json['serieId'] is String ? json['serieId'] as String : null,
    serieNombre: json['serieNombre'] is String
        ? json['serieNombre'] as String
        : null,
    temporada: int.tryParse(texto(json['temporada'])),
    numero: int.tryParse(texto(json['numero'])),
  );
}

class HistorialService extends ChangeNotifier {
  String? _key;
  SharedPreferences? _prefs;
  Future<void>? _carga;
  Future<void> _escrituras = Future.value();
  List<Progreso> registros = [];
  Future<void> get listo => _carga ?? Future.value();

  Future<void> abrir(String usuarioId, XtreamCredenciales credenciales) {
    final huella = sha256.convert(
      utf8.encode(
        '${credenciales.url}\u001f${credenciales.usuario}\u001f${credenciales.password}',
      ),
    );
    final key = 'familia_tv_historial_${usuarioId}_$huella';
    if (_key == key) return _carga ?? Future.value();
    _key = key;
    registros = [];
    notifyListeners();
    return _carga = _leer(key);
  }

  Future<void> _leer(String key) async {
    try {
      await _escrituras;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      final data = raw == null ? null : jsonDecode(raw);
      if (_key != key) return;
      _prefs = prefs;
      registros = data is List
          ? data
                .whereType<Map>()
                .map((e) => Progreso.fromJson(Map<String, dynamic>.from(e)))
                .where((e) => e.id.isNotEmpty && e.posicionMs > 0)
                .toList()
          : [];
      registros.sort((a, b) => b.actualizadoMs.compareTo(a.actualizadoMs));
      notifyListeners();
    } catch (_) {
      if (_key == key) {
        registros = [];
        notifyListeners();
      }
    }
  }

  Progreso? buscar(TipoProgreso tipo, String id) {
    for (final item in registros) {
      if (item.tipo == tipo && item.id == id) return item;
    }
    return null;
  }

  Future<void> guardar(
    Progreso progreso,
    XtreamCredenciales credenciales,
  ) async {
    if (_prefs == null) await _carga;
    final key = _key;
    final prefs = _prefs;
    if (key == null || prefs == null) return;
    if (progreso.posicionMs < 10000) return;
    final sinImagen = _imagenSegura(progreso.imagen, credenciales);
    final valor = Progreso(
      tipo: progreso.tipo,
      id: progreso.id,
      titulo: progreso.titulo,
      extension: progreso.extension,
      posicionMs: progreso.posicionMs,
      duracionMs: progreso.duracionMs,
      actualizadoMs: progreso.actualizadoMs,
      imagen: sinImagen,
      serieId: progreso.serieId,
      serieNombre: progreso.serieNombre,
      temporada: progreso.temporada,
      numero: progreso.numero,
    );
    registros.removeWhere((e) => e.clave == valor.clave);
    final terminado =
        valor.duracionMs > 0 && valor.posicionMs >= valor.duracionMs * .95;
    if (!terminado) registros.insert(0, valor);
    if (registros.length > 30) registros = registros.take(30).toList();
    notifyListeners();
    final serializado = jsonEncode(registros.map((e) => e.toJson()).toList());
    _escrituras = _escrituras
        .then((_) async {
          await prefs.setString(key, serializado);
        })
        .catchError((Object _) {});
    await _escrituras;
  }

  void cerrar() {
    _key = null;
    _prefs = null;
    _carga = null;
    registros = [];
    notifyListeners();
  }

  String? _imagenSegura(String? url, XtreamCredenciales credenciales) {
    if (url == null) return null;
    for (final secreto in [credenciales.usuario, credenciales.password]) {
      if (secreto.isNotEmpty &&
          (url.contains(secreto) ||
              url.contains(Uri.encodeComponent(secreto)))) {
        return null;
      }
    }
    return url;
  }
}
