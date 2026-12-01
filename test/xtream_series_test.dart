import 'dart:convert';
import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/xtream_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('carga series y episodios con el parámetro series_id', () async {
    final solicitudes = <Uri>[];
    final client = MockClient((request) async {
      solicitudes.add(request.url);
      final action = request.url.queryParameters['action'];
      final data = switch (action) {
        'get_series_categories' => [
          {'category_id': 1, 'category_name': 'Estrenos'},
        ],
        'get_series' => [
          {
            'series_id': 42,
            'name': 'Mi serie',
            'cover': 'https://img.test/poster.jpg',
            'rating': 8.5,
            'last_modified': '1700000000',
          },
        ],
        'get_series_info' => {
          'episodes': {
            '2': [
              {
                'id': '900',
                'title': 'El regreso',
                'episode_num': 3,
                'container_extension': 'mkv',
                'info': {'movie_image': 'https://img.test/e.jpg'},
              },
            ],
          },
        },
        _ => <String, dynamic>{},
      };
      return http.Response(jsonEncode(data), 200);
    });
    final api = XtreamService(
      const XtreamCredenciales('http://servidor.test:8080', 'usuario', 'clave'),
      client: client,
    );
    expect((await api.categoriasSeries()).single.nombre, 'Estrenos');
    final serie = (await api.series('1')).single;
    expect(serie.id, '42');
    expect(serie.rating, '8.5');
    final episodio = (await api.episodios(serie.id)).single;
    expect(episodio.etiqueta, 'T02 · E03');
    expect(
      api.urlEpisodio(episodio),
      'http://servidor.test:8080/series/usuario/clave/900.mkv',
    );
    expect(solicitudes[2].queryParameters['series_id'], '42');
    expect(solicitudes[2].queryParameters.containsKey('category_id'), isFalse);
    api.cerrar();
  });
}
