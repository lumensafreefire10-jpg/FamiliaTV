import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/listas_personales_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _AlmacenEnMemoria implements AlmacenListasPersonales {
  final datos = <String, String>{};

  @override
  Future<String?> leer(String clave) async => datos[clave];

  @override
  Future<void> escribir(String clave, String valor) async {
    datos[clave] = valor;
  }
}

void main() {
  test('guarda listas personales por cuenta y permite quitarlas', () async {
    final almacen = _AlmacenEnMemoria();
    final servicio = ListasPersonalesService(almacen: almacen);
    const primera = XtreamCredenciales('http://uno.test', 'u1', 'p1');
    const segunda = XtreamCredenciales('https://dos.test', 'u2', 'p2');

    expect((await servicio.agregar('cuenta-a', primera)).single.id, -1);
    final listas = await servicio.agregar('cuenta-a', segunda);
    expect(listas.map((e) => e.id), [-1, -2]);
    expect((await servicio.cargar('cuenta-a')).last.credenciales, segunda);
    expect(await servicio.cargar('cuenta-b'), isEmpty);
    await expectLater(
      servicio.agregar('cuenta-a', primera),
      throwsFormatException,
    );
    await expectLater(servicio.eliminar('cuenta-a', 35), throwsFormatException);

    final restantes = await servicio.eliminar('cuenta-a', -1);
    expect(restantes.map((e) => e.id), [-2]);
    expect((await servicio.cargar('cuenta-a')).single.credenciales, segunda);
  });

  test('acepta URL base y rechaza enlaces de playlist y campos vacíos', () {
    expect(
      ListasPersonalesService.validarCredenciales(
        ' http://servidor.test:8080/ ',
        ' usuario ',
        'clave',
      ),
      const XtreamCredenciales('http://servidor.test:8080', 'usuario', 'clave'),
    );
    expect(
      () => ListasPersonalesService.validarCredenciales(
        'http://servidor.test/get.php?username=u&password=p',
        'u',
        'p',
      ),
      throwsFormatException,
    );
    expect(
      () => ListasPersonalesService.validarCredenciales(
        'http://servidor.test',
        '',
        'p',
      ),
      throwsFormatException,
    );
  });
}
