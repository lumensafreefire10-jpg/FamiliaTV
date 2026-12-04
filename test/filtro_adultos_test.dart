import 'package:flutter_test/flutter_test.dart';
import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/filtro_adultos.dart';

void main() {
  const categorias = [
    Categoria('1', 'Noticias'),
    Categoria('2', 'ADÚLTOS +18'),
    Categoria('3', 'Películas'),
    Categoria('4', 'Vacía'),
  ];
  StreamItem item(
    String id,
    String nombre,
    String categoria, {
    bool adulto = false,
  }) => StreamItem(
    id: id,
    nombre: nombre,
    imagen: null,
    categoriaId: categoria,
    extension: 'mp4',
    rating: null,
    isAdult: adulto,
  );

  test('oculta nombres con tildes y mayúsculas y categorías vacías', () {
    final filtro = FiltroAdultos(ocultar: true);
    final items = [
      item('1', 'Canal normal', '1'),
      item('2', 'PORNÓ especial', '3'),
      item('3', 'Sin pista en el nombre', '2'),
    ];
    expect(filtro.itemsVisibles(items, categorias).map((e) => e.id), ['1']);
    expect(filtro.categoriasVisibles(categorias, items).map((e) => e.id), [
      '1',
    ]);
  });

  test('interpreta is_adult numérico, texto y booleano', () {
    final raws = [
      1,
      '1',
      true,
      'true',
      'TRUE',
      0,
      '0',
      null,
      '',
      false,
      'false',
    ];
    final marcados = raws
        .map(
          (raw) => StreamItem.fromJson({
            'stream_id': '1',
            'name': 'Contenido',
            'category_id': '1',
            'is_adult': raw,
          }),
        )
        .toList();
    expect(marcados.map((e) => e.isAdult), [
      true,
      true,
      true,
      true,
      true,
      false,
      false,
      false,
      false,
      false,
      false,
    ]);
    final filtro = FiltroAdultos(ocultar: true);
    expect(filtro.itemsVisibles(marcados, categorias).length, 6);
  });

  test('no oculta todos los canales cuando is_adult es cero', () {
    final filtro = FiltroAdultos(ocultar: true, palabras: [' ', '', 'x']);
    final normales = [
      StreamItem.fromJson({
        'stream_id': 1,
        'name': 'América TV',
        'category_id': 7,
        'is_adult': '0',
      }),
      StreamItem.fromJson({
        'stream_id': 2,
        'name': 'Canal 18',
        'category_id': '7',
        'is_adult': 0,
      }),
      StreamItem.fromJson({
        'stream_id': 4,
        'name': 'Canal sin campo de adulto',
        'category_id': '7',
      }),
    ];
    final adulto = StreamItem.fromJson({
      'stream_id': 3,
      'name': 'Otro canal',
      'category_id': 7,
      'is_adult': '1',
    });
    final categoriasLive = [
      Categoria.fromJson({'category_id': '7', 'category_name': 'TV en vivo'}),
    ];
    expect(filtro.palabras, isEmpty);
    expect(
      filtro.itemsVisibles([...normales, adulto], categoriasLive),
      normales,
    );
    expect(
      filtro.categoriasVisibles(categoriasLive, [...normales, adulto]),
      categoriasLive,
    );
  });

  test('mantiene +18 y no confunde Canal 18 con contenido adulto', () {
    final filtro = FiltroAdultos(ocultar: true, palabras: [' ', 'x', ' +18 ']);
    expect(filtro.palabras, ['+18']);
    final items = [item('1', 'Canal 18', '1'), item('2', 'Canal +18', '1')];
    expect(filtro.itemsVisibles(items, categorias).map((e) => e.id), ['1']);
  });

  test('solo cruza ids de categoría no vacíos como texto', () {
    final filtro = FiltroAdultos(ocultar: true);
    final categoriasLive = [
      Categoria.fromJson({'category_id': 18, 'category_name': 'Adultos'}),
      const Categoria('', 'Adultos sin id'),
    ];
    final normalSinCategoria = StreamItem.fromJson({
      'stream_id': 1,
      'name': 'América TV',
      'category_id': null,
      'is_adult': '0',
    });
    final ocultoPorCategoria = StreamItem.fromJson({
      'stream_id': 2,
      'name': 'Canal sin marca',
      'category_id': '18',
      'is_adult': '0',
    });
    expect(filtro.categoriasOcultas(categoriasLive), {'18'});
    expect(
      filtro.itemsVisibles([
        normalSinCategoria,
        ocultoPorCategoria,
      ], categoriasLive),
      [normalSinCategoria],
    );
  });

  test(
    'permite todo el contenido cuando el administrador desactiva el filtro',
    () {
      final filtro = FiltroAdultos(ocultar: false);
      final items = [item('1', 'XXX', '2', adulto: true)];
      expect(filtro.itemsVisibles(items, categorias), items);
    },
  );
}
