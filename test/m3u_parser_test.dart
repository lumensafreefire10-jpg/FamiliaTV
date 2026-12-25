import 'dart:convert';
import 'dart:typed_data';
import 'package:familia_tv/services/m3u_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee EXTINF con atributos: nombre, logo y grupo', () {
    final r = M3uParser.parsear('''
#EXTM3U x-tvg-url="http://epg.test/guia.xml"
#EXTINF:-1 tvg-id="c1" tvg-name="Canal Uno" tvg-logo="http://img.test/1.png" group-title="Noticias",Canal Uno HD
http://srv.test/live/u/p/1.ts
''');
    expect(r.canales, hasLength(1));
    final canal = r.canales.single;
    expect(canal.nombre, 'Canal Uno HD');
    expect(canal.imagen, 'http://img.test/1.png');
    expect(canal.categoriaId, 'Noticias');
    expect(r.categoriasCanales.single.nombre, 'Noticias');
    expect(r.urls[canal.id], 'http://srv.test/live/u/p/1.ts');
    expect(r.peliculas, isEmpty);
  });

  test('lee EXTINF sin atributos y usa "Sin categoría"', () {
    final r = M3uParser.parsear('''
#EXTM3U
#EXTINF:-1,Radio Local
http://srv.test/radio
#EXTINF:0,
http://srv.test/sin-nombre
''');
    expect(r.canales.map((e) => e.nombre), ['Radio Local', 'Sin nombre']);
    expect(
      r.canales.every((e) => e.categoriaId == M3uParser.sinCategoria),
      isTrue,
    );
    expect(r.categoriasCanales.single.id, M3uParser.sinCategoria);
    expect(r.canales.first.imagen, isNull);
  });

  test('respeta comas dentro de comillas y comillas simples', () {
    final r = M3uParser.parsear('''
#EXTM3U
#EXTINF:-1 tvg-logo='https://img.test/a,b.png' group-title="Cine, Acción",Película, la secuela
http://srv.test/movie/u/p/10.mkv
''');
    final pelicula = r.peliculas.single;
    expect(pelicula.nombre, 'Película, la secuela');
    expect(pelicula.categoriaId, 'Cine, Acción');
    expect(pelicula.imagen, 'https://img.test/a,b.png');
    expect(pelicula.extension, 'mkv');
  });

  test('ignora líneas vacías, espacios y otras directivas', () {
    final r = M3uParser.parsear(
      '\uFEFF\r\n  #EXTM3U\r\n\r\n'
      '#EXTINF:-1 group-title="Deportes",Gol TV\r\n'
      '#EXTVLCOPT:http-user-agent=Algo\r\n'
      '\r\n'
      '   http://srv.test/gol.m3u8   \r\n'
      '\r\n',
    );
    expect(r.canales.single.nombre, 'Gol TV');
    expect(r.urls[r.canales.single.id], 'http://srv.test/gol.m3u8');
  });

  test('clasifica películas, series y canales por URL', () {
    expect(
      M3uParser.clasificar('http://s.test/movie/u/p/1.ts'),
      TipoEntradaM3u.pelicula,
    );
    for (final ext in ['mp4', 'mkv', 'avi', 'mov', 'MP4']) {
      expect(
        M3uParser.clasificar('http://s.test/vod/peli.$ext?token=1'),
        TipoEntradaM3u.pelicula,
      );
    }
    expect(
      M3uParser.clasificar('http://s.test/series/u/p/5.mkv'),
      TipoEntradaM3u.serie,
    );
    expect(
      M3uParser.clasificar('http://s.test/live/u/p/1.m3u8'),
      TipoEntradaM3u.canal,
    );
    expect(M3uParser.clasificar('http://s.test/1'), TipoEntradaM3u.canal);
  });

  test('separa películas y omite series', () {
    final r = M3uParser.parsear('''
#EXTM3U
#EXTINF:-1 group-title="Estrenos",Peli 1
http://s.test/movie/u/p/1.mp4
#EXTINF:-1 group-title="Series",Serie T1E1
http://s.test/series/u/p/2.mkv
#EXTINF:-1 group-title="Noticias",Canal 1
http://s.test/live/u/p/3.ts
#EXTINF:-1 group-title="Estrenos",Peli 2
http://cdn.test/peli2.avi
''');
    expect(r.peliculas.map((e) => e.nombre), ['Peli 1', 'Peli 2']);
    expect(r.canales.map((e) => e.nombre), ['Canal 1']);
    expect(r.categoriasPeliculas.map((e) => e.id), ['Estrenos']);
    expect(r.categoriasCanales.map((e) => e.id), ['Noticias']);
    expect(r.total, 3);
    expect(r.urls.values, isNot(contains('http://s.test/series/u/p/2.mkv')));
  });

  test('descarta un EXTINF sin URL y usa EXTGRP si falta group-title', () {
    final r = M3uParser.parsear('''
#EXTM3U
#EXTINF:-1,Huérfano
#EXTINF:-1,Con grupo
#EXTGRP:Variedades
http://s.test/ok
http://s.test/url-sin-extinf
''');
    expect(r.canales.single.nombre, 'Con grupo');
    expect(r.canales.single.categoriaId, 'Variedades');
  });

  test('el ID no contiene la URL y es estable', () {
    const url = 'http://s.test/live/usuario/clave/1.ts';
    final id = M3uParser.idDeUrl(url);
    expect(id, M3uParser.idDeUrl(url));
    expect(id, isNot(contains('clave')));
    expect(id, isNot(contains('usuario')));
  });

  test('rechaza un archivo sin #EXTM3U', () {
    expect(
      () => M3uParser.parsear('#EXTINF:-1,Canal\nhttp://s.test/1'),
      throwsFormatException,
    );
    expect(() => M3uParser.parsear('<html></html>'), throwsFormatException);
    expect(() => M3uParser.parsear(''), throwsFormatException);
  });

  test('un archivo #EXTM3U sin entradas queda vacío', () {
    expect(M3uParser.parsear('#EXTM3U\n\n').total, 0);
  });

  test('parsearBytes decodifica UTF-8', () {
    final bytes = Uint8List.fromList(
      utf8.encode(
        '#EXTM3U\n#EXTINF:-1 group-title="Niños",Canción\nhttp://s.test/1\n',
      ),
    );
    final r = M3uParser.parsearBytes(bytes);
    expect(r.canales.single.nombre, 'Canción');
    expect(r.canales.single.categoriaId, 'Niños');
  });
}
