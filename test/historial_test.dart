import 'package:familia_tv/models.dart';
import 'package:familia_tv/services/historial_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('recupera el avance sin persistir credenciales Xtream', () async {
    SharedPreferences.setMockInitialValues({});
    const cred = XtreamCredenciales(
      'http://servidor.test',
      'usuarioPrivado',
      'clavePrivada',
    );
    final historial = HistorialService();
    await historial.abrir('persona-1', cred);
    await historial.guardar(
      Progreso(
        tipo: TipoProgreso.pelicula,
        id: '12',
        titulo: 'Mi película',
        extension: 'mp4',
        posicionMs: 60000,
        duracionMs: 120000,
        actualizadoMs: 1,
        imagen: 'http://img.test/usuarioPrivado/poster.jpg',
      ),
      cred,
    );
    final prefs = await SharedPreferences.getInstance();
    final valores = prefs
        .getKeys()
        .map((key) => '$key=${prefs.getString(key)}')
        .join(' ');
    expect(valores, isNot(contains(cred.usuario)));
    expect(valores, isNot(contains(cred.password)));
    historial.dispose();

    final siguiente = HistorialService();
    await siguiente.abrir('persona-1', cred);
    expect(siguiente.registros.single.posicionMs, 60000);
    expect(siguiente.registros.single.imagen, isNull);
    await siguiente.guardar(
      const Progreso(
        tipo: TipoProgreso.pelicula,
        id: '12',
        titulo: 'Mi película',
        extension: 'mp4',
        posicionMs: 5000,
        duracionMs: 120000,
        actualizadoMs: 2,
      ),
      cred,
    );
    expect(siguiente.registros.single.posicionMs, 60000);
    await siguiente.guardar(
      Progreso(
        tipo: TipoProgreso.pelicula,
        id: '12',
        titulo: 'Mi película',
        extension: 'mp4',
        posicionMs: 118000,
        duracionMs: 120000,
        actualizadoMs: 2,
      ),
      cred,
    );
    expect(siguiente.registros, isEmpty);
    siguiente.dispose();
  });
}
