import 'package:flutter_test/flutter_test.dart';
import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/xtream_service.dart';

void main() {
  test('interpreta identificadores y ratings de Xtream como texto', () {
    final item = StreamItem.fromJson({
      'stream_id': 42,
      'name': 'Película',
      'category_id': 7,
      'rating': 8.5,
      'stream_icon': 'ftp://invalid',
    });
    expect(item.id, '42');
    expect(item.categoriaId, '7');
    expect(item.rating, '8.5');
    expect(item.imagen, isNull);
    expect(item.extension, 'mp4');
  });

  test('muestra el motivo de bloqueo y fecha local', () {
    final rechazo = Rechazo.fromJson({
      'motivo': 'vencido',
      'vencio': '2026-11-20',
      'contacto': <String, dynamic>{},
    });
    expect(rechazo.titulo, 'Tu cuenta venció');
    expect(rechazo.detalle, contains('20/11/2026'));
    expect(rechazo.pedido, 'renovar mi mes');
  });

  test('codifica las credenciales en la URL de reproducción', () {
    final api = XtreamService(
      const XtreamCredenciales(
        'http://servidor.test:8080',
        'usuario+1',
        'clave/con espacio',
      ),
    );
    const canal = StreamItem(
      id: '42',
      nombre: 'Canal',
      imagen: null,
      categoriaId: '1',
      extension: 'mp4',
      rating: null,
    );
    final url = Uri.parse(api.urlCanal(canal, 'm3u8'));
    expect(url.pathSegments, [
      'live',
      'usuario+1',
      'clave/con espacio',
      '42.m3u8',
    ]);
    expect(url.toString(), contains('clave%2Fcon%20espacio'));
    api.cerrar();
  });
}
