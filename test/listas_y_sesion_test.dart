import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/sesion_equipo_service.dart';
import 'package:familia_tv/services/xtream_service.dart';

void main() {
  final base = <String, dynamic>{
    'nombre': 'Familia',
    'vence': '2027-01-01',
    'dias_restantes': 20,
    'contacto': {'whatsapp': '123'},
  };

  test(
    'lee varias listas en orden sin usar el nombre interno como etiqueta',
    () {
      final acceso = Acceso.fromJson({
        ...base,
        'listas': [
          {
            'id': 35,
            'nombre': 'Dato interno',
            'proveedor': 'SuperX',
            'estado': null,
            'url': 'http://uno.test',
            'usuario': 'u1',
            'password': 'p1',
          },
          {
            'id': 36,
            'nombre': 'Dato interno 2',
            'proveedor': null,
            'estado': 'Active',
            'url': 'http://dos.test',
            'usuario': 'u2',
            'password': 'p2',
          },
        ],
        'xtream': {
          'url': 'http://anterior.test',
          'usuario': 'x',
          'password': 'y',
        },
      });
      expect(acceso.listas.map((e) => e.id), [35, 36]);
      expect(acceso.listas.first.proveedor, 'SuperX');
      expect(acceso.xtream.url, 'http://uno.test');
      expect(acceso.ocultarAdultos, true);
    },
  );

  test('usa xtream únicamente si no llegó listas', () {
    final acceso = Acceso.fromJson({
      ...base,
      'xtream': {'url': 'http://antiguo.test', 'usuario': 'u', 'password': 'p'},
    });
    expect(acceso.listas.single.id, 0);
    expect(acceso.listas.single.url, 'http://antiguo.test');
    expect(
      () => Acceso.fromJson({
        ...base,
        'listas': [],
        'xtream': {
          'url': 'http://antiguo.test',
          'usuario': 'u',
          'password': 'p',
        },
      }),
      throwsFormatException,
    );
  });

  test(
    'verifica auth y estado del player_api antes de usar una lista',
    () async {
      XtreamService api(Object auth, String estado) => XtreamService(
        const XtreamCredenciales('http://lista.test', 'u', 'p'),
        client: MockClient(
          (_) async => http.Response(
            jsonEncode({
              'user_info': {
                'auth': auth,
                'status': estado,
                'allowed_output_formats': ['ts'],
              },
            }),
            200,
          ),
        ),
      );
      final activa = api(1, 'Active');
      await activa.verificar();
      expect(activa.formatoEnVivo, 'ts');
      activa.cerrar();
      for (final caida in [api(0, 'Active'), api(1, 'Expired')]) {
        await expectLater(caida.verificar(), throwsStateError);
        caida.cerrar();
      }
    },
  );

  test('rechaza HTTP distinto de 200 aunque traiga datos válidos', () async {
    final api = XtreamService(
      const XtreamCredenciales('http://lista.test', 'u', 'p'),
      client: MockClient(
        (_) async => http.Response(
          jsonEncode({
            'user_info': {'auth': 1, 'status': 'Active'},
          }),
          503,
        ),
      ),
    );
    await expectLater(api.verificar(), throwsStateError);
    api.cerrar();
  });

  test('interpreta los otros equipos sin exponer datos adicionales', () {
    final respuesta = RespuestaSesionEquipo.fromJson({
      'ok': false,
      'motivo': 'en_uso',
      'otros': [
        {'modelo': 'Samsung A54', 'contenido': 'ATV'},
      ],
    });
    expect(respuesta.ok, false);
    expect(respuesta.motivo, 'en_uso');
    expect(respuesta.otros.single.modelo, 'Samsung A54');
    expect(respuesta.otros.single.contenido, 'ATV');
  });

  test('cuenta los equipos desplazados y prioriza el modelo del aviso', () {
    final inicio = RespuestaSesionEquipo.fromJson({
      'ok': true,
      'desplazados': 1,
    });
    expect(inicio.ok, true);
    expect(inicio.desplazados, 1);

    final confirmacion = RespuestaSesionEquipo.fromJson({
      'ok': false,
      'motivo': 'desplazado',
      'otros': [
        {'modelo': 'Modelo antiguo'},
      ],
    });
    expect(
      confirmacion.conModelo('Samsung A54').otros.first.modelo,
      'Samsung A54',
    );
    expect(confirmacion.conModelo('').otros.first.modelo, 'Modelo antiguo');
  });
}
