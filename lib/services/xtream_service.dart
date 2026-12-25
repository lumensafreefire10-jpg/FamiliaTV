import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models.dart';
import 'fuente_lista.dart';

/// Datos de `user_info` de `player_api.php`.
class InfoCuentaXtream {
  const InfoCuentaXtream({
    required this.autenticado,
    required this.estado,
    required this.vence,
    required this.formatos,
  });
  final bool autenticado;
  final String estado;

  /// Fecha ISO (aaaa-mm-dd) de `exp_date`, o null si no vence.
  final String? vence;
  final List<String> formatos;

  bool get activa => autenticado && estado == 'Active';

  factory InfoCuentaXtream.fromJson(Map info) {
    final segundos = int.tryParse(texto(info['exp_date']).trim());
    String? vence;
    if (segundos != null && segundos > 0) {
      final fecha = DateTime.fromMillisecondsSinceEpoch(segundos * 1000);
      vence =
          '${fecha.year.toString().padLeft(4, '0')}-'
          '${fecha.month.toString().padLeft(2, '0')}-'
          '${fecha.day.toString().padLeft(2, '0')}';
    }
    final formatos = info['allowed_output_formats'];
    return InfoCuentaXtream(
      autenticado: texto(info['auth']) == '1',
      estado: texto(info['status']),
      vence: vence,
      formatos: formatos is List ? formatos.map(texto).toList() : const [],
    );
  }
}

class XtreamService implements FuenteLista {
  XtreamService(this.credenciales, {http.Client? client})
    : _client = client ?? http.Client();
  @override
  final XtreamCredenciales credenciales;
  final http.Client _client;
  @override
  String formatoEnVivo = 'm3u8';
  static const _userAgent = 'Mozilla/5.0 (Linux; Android) FamiliaTV/1.0';

  @override
  bool get reintentaFormatos => true;

  @override
  void cerrar() => _client.close();

  Uri _url(List<String> segmentos, [Map<String, String>? params]) {
    final base = Uri.parse(credenciales.url);
    if (base.scheme != 'http' && base.scheme != 'https') {
      throw const FormatException('La URL de la lista no es válida.');
    }
    return base.replace(
      pathSegments: [
        ...base.pathSegments.where((s) => s.isNotEmpty),
        ...segmentos,
      ],
      queryParameters: params,
    );
  }

  Uri _apiUrl(String? accion, String? categoria, {bool esSerieId = false}) {
    final parametros = <String, String>{
      'username': credenciales.usuario,
      'password': credenciales.password,
    };
    if (accion != null) parametros['action'] = accion;
    if (categoria != null) {
      parametros[esSerieId ? 'series_id' : 'category_id'] = categoria;
    }
    return _url(['player_api.php'], parametros);
  }

  Future<dynamic> _get(
    String? accion,
    String? categoria, {
    bool esSerieId = false,
  }) async {
    final response = await _client
        .get(
          _apiUrl(accion, categoria, esSerieId: esSerieId),
          headers: {'User-Agent': _userAgent},
        )
        .timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError(
        'El servidor de la lista respondió ${response.statusCode}.',
      );
    }
    return jsonDecode(utf8.decode(response.bodyBytes));
  }

  /// Consulta `player_api.php` sin acción (plazo de 15 segundos).
  Future<InfoCuentaXtream> consultarCuenta() async {
    final response = await _client
        .get(_apiUrl(null, null), headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 15));
    if (response.statusCode != 200) {
      throw StateError('La lista no respondió.');
    }
    final data = jsonDecode(utf8.decode(response.bodyBytes));
    if (data is! Map || data['user_info'] is! Map) {
      throw const FormatException('Respuesta Xtream inválida.');
    }
    return InfoCuentaXtream.fromJson(data['user_info'] as Map);
  }

  @override
  Future<void> verificar() async {
    final info = await consultarCuenta();
    if (!info.activa) {
      throw StateError('La lista no está activa.');
    }
    final values = info.formatos;
    if (values.isNotEmpty) {
      formatoEnVivo = values.contains('m3u8')
          ? 'm3u8'
          : values.contains('ts')
          ? 'ts'
          : 'm3u8';
    }
  }

  @override
  Future<List<Categoria>> categorias(bool peliculas) async {
    final data = await _get(
      peliculas ? 'get_vod_categories' : 'get_live_categories',
      null,
    );
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => Categoria.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }

  @override
  Future<List<StreamItem>> items(bool peliculas, String? categoria) async {
    final data = await _get(
      peliculas ? 'get_vod_streams' : 'get_live_streams',
      categoria,
    );
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => StreamItem.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }

  @override
  Future<List<Categoria>> categoriasSeries() async {
    final data = await _get('get_series_categories', null);
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => Categoria.fromJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }

  @override
  Future<List<StreamItem>> series(String? categoria) async {
    final data = await _get('get_series', categoria);
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((e) => StreamItem.fromSerieJson(Map<String, dynamic>.from(e)))
        .where((e) => e.id.isNotEmpty)
        .toList();
  }

  @override
  Future<List<Episodio>> episodios(String serieId) async {
    final data = await _get('get_series_info', serieId, esSerieId: true);
    if (data is! Map || data['episodes'] is! Map) return [];
    final seasons = data['episodes'] as Map;
    final result = <Episodio>[];
    for (final entry in seasons.entries) {
      final temporada = int.tryParse(texto(entry.key)) ?? 0;
      final values = entry.value;
      if (values is! List) continue;
      result.addAll(
        values
            .whereType<Map>()
            .map(
              (e) => Episodio.fromJson(Map<String, dynamic>.from(e), temporada),
            )
            .where((e) => e.id.isNotEmpty),
      );
    }
    result.sort((a, b) {
      final bySeason = a.temporada.compareTo(b.temporada);
      return bySeason != 0 ? bySeason : a.numero.compareTo(b.numero);
    });
    return result;
  }

  @override
  String urlCanal(StreamItem item, String formato) => _url([
    'live',
    credenciales.usuario,
    credenciales.password,
    '${item.id}.$formato',
  ]).toString();

  @override
  String urlPelicula(StreamItem item, {String? formato}) => _url([
    'movie',
    credenciales.usuario,
    credenciales.password,
    '${item.id}.${formato ?? item.extension}',
  ]).toString();

  @override
  String urlEpisodio(Episodio episodio) => _url([
    'series',
    credenciales.usuario,
    credenciales.password,
    '${episodio.id}.${episodio.extension}',
  ]).toString();
}
