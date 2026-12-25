import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import '../models.dart';

/// Resultado de leer un archivo M3U: canales en vivo y películas por grupo.
///
/// Las URL de reproducción quedan solo en [urls] (en memoria); los elementos
/// usan un ID derivado de la URL para que el historial no guarde la URL.
class ResultadoM3u {
  const ResultadoM3u({
    required this.categoriasCanales,
    required this.canales,
    required this.categoriasPeliculas,
    required this.peliculas,
    required this.urls,
  });

  final List<Categoria> categoriasCanales;
  final List<StreamItem> canales;
  final List<Categoria> categoriasPeliculas;
  final List<StreamItem> peliculas;
  final Map<String, String> urls;

  int get total => canales.length + peliculas.length;
}

enum TipoEntradaM3u { canal, pelicula, serie }

class M3uParser {
  const M3uParser._();

  static const sinCategoria = 'Sin categoría';
  static const _extensionesPelicula = ['.mp4', '.mkv', '.avi', '.mov'];

  /// Punto de entrada para `compute()`: decodifica y lee los bytes.
  static ResultadoM3u parsearBytes(Uint8List bytes) =>
      parsear(utf8.decode(bytes, allowMalformed: true));

  /// Lanza [FormatException] si el texto no empieza con `#EXTM3U`.
  static ResultadoM3u parsear(String contenido) {
    var texto = contenido;
    if (texto.startsWith('\uFEFF')) texto = texto.substring(1);
    texto = texto.trimLeft();
    if (!texto.toUpperCase().startsWith('#EXTM3U')) {
      throw const FormatException('El archivo no empieza con #EXTM3U.');
    }

    final categoriasCanales = <String, Categoria>{};
    final categoriasPeliculas = <String, Categoria>{};
    final canales = <StreamItem>[];
    final peliculas = <StreamItem>[];
    final urls = <String, String>{};

    _Extinf? pendiente;
    String? grupoExtgrp;
    for (final linea in const LineSplitter().convert(texto)) {
      final valor = linea.trim();
      if (valor.isEmpty) continue;
      if (valor.startsWith('#')) {
        final mayus = valor.toUpperCase();
        if (mayus.startsWith('#EXTINF')) {
          // Un #EXTINF sin URL se descarta al llegar el siguiente.
          pendiente = _Extinf.leer(valor);
          grupoExtgrp = null;
        } else if (mayus.startsWith('#EXTGRP:')) {
          grupoExtgrp = valor.substring(8).trim();
        }
        continue;
      }
      final entrada = pendiente;
      pendiente = null;
      if (entrada == null) continue;
      final url = valor;
      final tipo = clasificar(url);
      if (tipo == TipoEntradaM3u.serie) continue;
      final grupo = entrada.grupo.isNotEmpty
          ? entrada.grupo
          : (grupoExtgrp ?? '').isNotEmpty
          ? grupoExtgrp!
          : sinCategoria;
      final id = idDeUrl(url);
      urls[id] = url;
      final esPelicula = tipo == TipoEntradaM3u.pelicula;
      final item = StreamItem(
        id: id,
        nombre: entrada.nombre,
        imagen: _imagen(entrada.logo),
        categoriaId: grupo,
        extension: _extension(url) ?? (esPelicula ? 'mp4' : 'ts'),
        rating: null,
      );
      (esPelicula ? categoriasPeliculas : categoriasCanales).putIfAbsent(
        grupo,
        () => Categoria(grupo, grupo),
      );
      (esPelicula ? peliculas : canales).add(item);
    }

    return ResultadoM3u(
      categoriasCanales: categoriasCanales.values.toList(),
      canales: canales,
      categoriasPeliculas: categoriasPeliculas.values.toList(),
      peliculas: peliculas,
      urls: urls,
    );
  }

  /// Película si la ruta contiene `/movie/` o termina en una extensión de
  /// video; serie si contiene `/series/`; si no, canal en vivo.
  static TipoEntradaM3u clasificar(String url) {
    final ruta = (Uri.tryParse(url)?.path ?? url).toLowerCase();
    final completa = url.toLowerCase();
    if (ruta.contains('/series/') || completa.contains('/series/')) {
      return TipoEntradaM3u.serie;
    }
    if (ruta.contains('/movie/') ||
        completa.contains('/movie/') ||
        _extensionesPelicula.any(ruta.endsWith)) {
      return TipoEntradaM3u.pelicula;
    }
    return TipoEntradaM3u.canal;
  }

  static String idDeUrl(String url) =>
      'm3u_${sha1.convert(utf8.encode(url)).toString().substring(0, 20)}';

  static String? _imagen(String logo) {
    final uri = Uri.tryParse(logo);
    return uri != null && (uri.scheme == 'http' || uri.scheme == 'https')
        ? logo
        : null;
  }

  static String? _extension(String url) {
    final ruta = Uri.tryParse(url)?.path ?? url;
    final ultimo = ruta.split('/').last;
    final punto = ultimo.lastIndexOf('.');
    if (punto <= 0 || punto == ultimo.length - 1) return null;
    final ext = ultimo.substring(punto + 1).toLowerCase();
    return RegExp(r'^[a-z0-9]{2,5}$').hasMatch(ext) ? ext : null;
  }
}

class _Extinf {
  const _Extinf(this.nombre, this.logo, this.grupo);
  final String nombre;
  final String logo;
  final String grupo;

  static final _atributo = RegExp(
    r'''([A-Za-z0-9_-]+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s,"']+))''',
  );

  /// Lee `#EXTINF:-1 tvg-logo="…" group-title="…",Nombre`.
  /// El nombre es lo que sigue a la primera coma fuera de comillas.
  static _Extinf leer(String linea) {
    final dosPuntos = linea.indexOf(':');
    final cuerpo = dosPuntos < 0 ? '' : linea.substring(dosPuntos + 1);
    var coma = -1;
    String? comilla;
    for (var i = 0; i < cuerpo.length; i++) {
      final c = cuerpo[i];
      if (comilla != null) {
        if (c == comilla) comilla = null;
      } else if (c == '"' || c == "'") {
        comilla = c;
      } else if (c == ',') {
        coma = i;
        break;
      }
    }
    final atributos = coma < 0 ? cuerpo : cuerpo.substring(0, coma);
    var nombre = coma < 0 ? '' : cuerpo.substring(coma + 1).trim();
    final valores = <String, String>{};
    for (final m in _atributo.allMatches(atributos)) {
      valores[m.group(1)!.toLowerCase()] =
          (m.group(2) ?? m.group(3) ?? m.group(4) ?? '').trim();
    }
    if (nombre.isEmpty) nombre = valores['tvg-name'] ?? '';
    if (nombre.isEmpty) nombre = 'Sin nombre';
    return _Extinf(
      nombre,
      valores['tvg-logo'] ?? '',
      valores['group-title'] ?? '',
    );
  }
}
