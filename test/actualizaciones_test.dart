import 'package:flutter_test/flutter_test.dart';
import 'package:familia_tv/services/actualizaciones_service.dart';

void main() {
  const configuracion = {
    'android': {
      'version': '1.1.4',
      'build': 6,
      'url': 'https://descargas.example.com/familia-tv.apk',
      'mensaje': 'Mejoras del reproductor',
    },
    'windows': {
      'version': '1.1.4',
      'build': 6,
      'url': 'https://descargas.example.com/familia-tv.zip',
    },
  };

  test('avisa solo a la plataforma con una versión más reciente', () {
    final android = AvisoActualizacion.desdeConfiguracion(
      configuracion,
      plataforma: 'android',
      versionActual: '1.1.3',
      compilacionActual: 5,
    );
    expect(android?.version, '1.1.4');
    expect(android?.mensaje, 'Mejoras del reproductor');

    final windows = AvisoActualizacion.desdeConfiguracion(
      configuracion,
      plataforma: 'windows',
      versionActual: '1.1.4',
      compilacionActual: 6,
    );
    expect(windows, isNull);
  });

  test('rechaza enlaces no seguros y versiones anteriores', () {
    final sinHttps = AvisoActualizacion.desdeConfiguracion(
      {
        'android': {
          'version': '2.0.0',
          'url': 'http://descargas.example.com/app.apk',
        },
      },
      plataforma: 'android',
      versionActual: '1.1.4',
      compilacionActual: 6,
    );
    expect(sinHttps, isNull);

    final anterior = AvisoActualizacion.desdeConfiguracion(
      {
        'android': {
          'version': '1.1.3',
          'build': 99,
          'url': 'https://descargas.example.com/app.apk',
        },
      },
      plataforma: 'android',
      versionActual: '1.1.4',
      compilacionActual: 6,
    );
    expect(anterior, isNull);
  });
}
