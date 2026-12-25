import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models.dart';
import 'fuente_lista.dart';
import 'm3u_parser.dart';

/// Lista M3U/M3U8 del modo invitado. Descarga el archivo una vez, lo lee en
/// un isolate y reproduce cada URL tal cual, sin alternar formatos.
class M3uService implements FuenteLista {
  M3uService(this.url, {http.Client? client, ResultadoM3u? previo})
    : _client = client ?? http.Client(),
      _resultado = previo;

  final String url;
  final http.Client _client;
  ResultadoM3u? _resultado;
  static const _userAgent = 'Mozilla/5.0 (Linux; Android) FamiliaTV/1.0';

  ResultadoM3u? get resultado => _resultado;

  /// Valida que el enlace sea http(s) con servidor.
  static String validarEnlace(String enlace) {
    final valor = enlace.trim();
    final uri = Uri.tryParse(valor);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      throw const FormatException(
        'Escribe el enlace completo de la lista (http o https).',
      );
    }
    return valor;
  }

  @override
  XtreamCredenciales get credenciales => XtreamCredenciales(url, '', '');

  @override
  String get formatoEnVivo => '';

  @override
  bool get reintentaFormatos => false;

  @override
  void cerrar() => _client.close();

  /// Descarga (plazo de 30 segundos) y lee el archivo si aún no está en
  /// memoria. Lanza [FormatException] si no es una lista M3U con contenido.
  @override
  Future<void> verificar() async {
    if (_resultado != null) return;
    final response = await _client
        .get(Uri.parse(url), headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('La lista no respondió.');
    }
    final resultado = await compute(M3uParser.parsearBytes, response.bodyBytes);
    if (resultado.total == 0) {
      throw const FormatException('La lista no tiene canales.');
    }
    _resultado = resultado;
  }

  @override
  Future<List<Categoria>> categorias(bool peliculas) async {
    await verificar();
    return peliculas
        ? _resultado!.categoriasPeliculas
        : _resultado!.categoriasCanales;
  }

  @override
  Future<List<StreamItem>> items(bool peliculas, String? categoria) async {
    await verificar();
    final todos = peliculas ? _resultado!.peliculas : _resultado!.canales;
    return categoria == null
        ? todos
        : todos.where((e) => e.categoriaId == categoria).toList();
  }

  @override
  Future<List<Categoria>> categoriasSeries() async => const [];

  @override
  Future<List<StreamItem>> series(String? categoria) async => const [];

  @override
  Future<List<Episodio>> episodios(String serieId) async => const [];

  @override
  String urlCanal(StreamItem item, String formato) =>
      _resultado?.urls[item.id] ?? '';

  @override
  String urlPelicula(StreamItem item, {String? formato}) =>
      _resultado?.urls[item.id] ?? '';

  @override
  String urlEpisodio(Episodio episodio) => '';
}
