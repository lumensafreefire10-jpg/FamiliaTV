import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/listas_invitado_repo.dart';
import 'package:familia_tv/services/listas_personales_service.dart';
import 'package:familia_tv/services/m3u_service.dart';
import 'package:familia_tv/services/sesion_service.dart';
import 'package:familia_tv/services/xtream_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _AlmacenEnMemoria implements AlmacenListasPersonales {
  final datos = <String, String>{};

  @override
  Future<String?> leer(String clave) async => datos[clave];

  @override
  Future<void> escribir(String clave, String valor) async {
    datos[clave] = valor;
  }
}

ListaXtream _xtream(String url, {int id = 0, String nombre = ''}) =>
    ListaXtream(
      id: id,
      nombre: nombre,
      proveedor: null,
      estado: 'Active',
      url: url,
      usuario: 'u',
      password: 'p',
      vence: '2027-03-12',
    );

ListaXtream _m3u(String url, {int id = 0}) => ListaXtream(
  id: id,
  nombre: '',
  proveedor: null,
  estado: null,
  url: url,
  usuario: '',
  password: '',
  tipo: TipoLista.m3u,
);

void main() {
  group('ListasInvitadoRepo', () {
    test('agrega, edita, elige y borra listas', () async {
      final almacen = _AlmacenEnMemoria();
      final repo = ListasInvitadoRepo(almacen: almacen);

      final vacio = await repo.cargar();
      expect(vacio.listas, isEmpty);
      expect(vacio.ocultarAdultos, isTrue);

      final a = await repo.guardar(_xtream('http://uno.test', nombre: 'Casa'));
      final b = await repo.guardar(_m3u('http://dos.test/lista.m3u'));
      expect(a.lista.id, 1);
      expect(b.lista.id, 2);
      expect(b.todas.map((e) => e.tipo), [TipoLista.xtream, TipoLista.m3u]);

      await repo.elegir(2);
      final editada = await repo.guardar(
        _xtream('http://uno.test', id: 1, nombre: 'Casa nueva'),
      );
      expect(editada.todas.first.nombre, 'Casa nueva');
      expect(editada.todas, hasLength(2));

      final datos = await repo.cargar();
      expect(datos.elegida, 2);
      expect(datos.listas.first.vence, '2027-03-12');
      expect(datos.listas.first.estado, 'Active');
      expect(datos.listas.last.url, 'http://dos.test/lista.m3u');

      expect(await repo.eliminar(2), hasLength(1));
      expect((await repo.cargar()).elegida, isNull);

      await repo.borrarTodo();
      expect((await repo.cargar()).listas, isEmpty);
    });

    test('rechaza duplicados y guarda el interruptor de adultos', () async {
      final repo = ListasInvitadoRepo(almacen: _AlmacenEnMemoria());
      await repo.guardar(_m3u('http://dos.test/lista.m3u'));
      await expectLater(
        repo.guardar(_m3u('http://dos.test/lista.m3u')),
        throwsFormatException,
      );
      await repo.guardarOcultarAdultos(false);
      expect((await repo.cargar()).ocultarAdultos, isFalse);
      await repo.borrarTodo();
      expect((await repo.cargar()).ocultarAdultos, isFalse);
    });

    test('omite entradas dañadas', () async {
      final almacen = _AlmacenEnMemoria();
      almacen.datos[ListasInvitadoRepo.clave] =
          '{"listas":[{"id":1,"tipo":"m3u","url":"ftp://x"},'
          '{"id":2,"tipo":"xtream","url":"http://ok.test","usuario":"u","password":"p"},'
          '{"id":-5,"tipo":"m3u","url":"http://neg.test"}]}';
      final datos = await ListasInvitadoRepo(almacen: almacen).cargar();
      expect(datos.listas.map((e) => e.id), [2]);
    });

    test('usa una clave distinta de las listas personales de cuentas', () {
      expect(
        ListasInvitadoRepo.clave,
        isNot(startsWith('familia_tv_listas_personales_')),
      );
    });
  });

  group('SesionService', () {
    test('recuerda el modo invitado y lo quita al usar una cuenta', () async {
      SharedPreferences.setMockInitialValues({});
      final sesion = SesionService();
      expect(await sesion.invitadoGuardado(), isFalse);
      await sesion.usarInvitado();
      expect(sesion.esInvitado, isTrue);
      expect(await SesionService().invitadoGuardado(), isTrue);
      await sesion.usarCuenta();
      expect(sesion.modo, ModoSesion.cuenta);
      expect(await SesionService().invitadoGuardado(), isFalse);
      await sesion.usarInvitado();
      await sesion.salir();
      expect(sesion.modo, ModoSesion.ninguno);
      expect(await SesionService().invitadoGuardado(), isFalse);
    });
  });

  test('M3uService valida el enlace y no reintenta formatos', () {
    expect(
      M3uService.validarEnlace(' http://s.test/get.php?type=m3u_plus '),
      'http://s.test/get.php?type=m3u_plus',
    );
    expect(
      () => M3uService.validarEnlace('s.test/lista.m3u'),
      throwsFormatException,
    );
    expect(
      () => M3uService.validarEnlace('ftp://s.test/a.m3u'),
      throwsFormatException,
    );
    final servicio = M3uService('http://s.test/a.m3u');
    expect(servicio.reintentaFormatos, isFalse);
    expect(
      XtreamService(
        const XtreamCredenciales('http://x.test', 'u', 'p'),
      ).reintentaFormatos,
      isTrue,
    );
    servicio.cerrar();
  });

  test('InfoCuentaXtream lee auth, estado y exp_date', () {
    final info = InfoCuentaXtream.fromJson({
      'auth': 1,
      'status': 'Expired',
      'exp_date': '1800000000',
      'allowed_output_formats': ['ts'],
    });
    expect(info.autenticado, isTrue);
    expect(info.activa, isFalse);
    expect(info.vence, matches(RegExp(r'^2027-01-1\d$')));
    expect(info.formatos, ['ts']);
    final sinFecha = InfoCuentaXtream.fromJson({'auth': 0, 'exp_date': null});
    expect(sinFecha.autenticado, isFalse);
    expect(sinFecha.vence, isNull);
  });
}
