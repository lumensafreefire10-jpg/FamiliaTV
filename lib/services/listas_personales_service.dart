import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models.dart';

abstract class AlmacenListasPersonales {
  Future<String?> leer(String clave);
  Future<void> escribir(String clave, String valor);
}

class _AlmacenSeguro implements AlmacenListasPersonales {
  const _AlmacenSeguro();
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> leer(String clave) => _storage.read(key: clave);

  @override
  Future<void> escribir(String clave, String valor) =>
      _storage.write(key: clave, value: valor);
}

/// Almacén cifrado del equipo (`flutter_secure_storage`), compartido por las
/// listas personales de cuentas y las del modo invitado.
const AlmacenListasPersonales almacenSeguroListas = _AlmacenSeguro();

class ListasPersonalesService {
  ListasPersonalesService({AlmacenListasPersonales? almacen})
    : _almacen = almacen ?? almacenSeguroListas;

  final AlmacenListasPersonales _almacen;

  String _clave(String usuarioId) => 'familia_tv_listas_personales_$usuarioId';

  static XtreamCredenciales validarCredenciales(
    String url,
    String usuario,
    String password,
  ) {
    final base = url.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(base);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const FormatException(
        'Escribe la URL base de Xtream (http o https).',
      );
    }
    if (usuario.trim().isEmpty || password.isEmpty) {
      throw const FormatException(
        'Escribe el usuario y la contraseña de la lista.',
      );
    }
    return XtreamCredenciales(base, usuario.trim(), password);
  }

  Future<List<ListaXtream>> cargar(String usuarioId) async {
    final raw = await _almacen.leer(_clave(usuarioId));
    if (raw == null || raw.isEmpty) return [];
    final data = jsonDecode(raw);
    if (data is! List) {
      throw const FormatException('Listas guardadas inválidas.');
    }
    final ids = <int>{};
    final listas = <ListaXtream>[];
    for (final entrada in data.whereType<Map>()) {
      final json = Map<String, dynamic>.from(entrada);
      final id = int.tryParse(texto(json['id']));
      if (id == null || id >= 0 || !ids.add(id)) continue;
      try {
        final credenciales = validarCredenciales(
          texto(json['url']),
          texto(json['usuario']),
          texto(json['password']),
        );
        listas.add(_lista(id, credenciales));
      } on FormatException {
        // Se omite solo la entrada dañada; las demás listas siguen disponibles.
      }
    }
    return listas;
  }

  Future<List<ListaXtream>> agregar(
    String usuarioId,
    XtreamCredenciales credenciales,
  ) async {
    final listas = await cargar(usuarioId);
    if (listas.any((e) => e.credenciales == credenciales)) {
      throw const FormatException('Esta lista ya está agregada.');
    }
    final siguienteId = listas.isEmpty
        ? -1
        : listas.map((e) => e.id).reduce((a, b) => a < b ? a : b) - 1;
    final nuevas = [...listas, _lista(siguienteId, credenciales)];
    await _guardar(usuarioId, nuevas);
    return nuevas;
  }

  Future<List<ListaXtream>> eliminar(String usuarioId, int id) async {
    if (id >= 0) {
      throw const FormatException('Solo puedes quitar listas personales.');
    }
    final listas = await cargar(usuarioId);
    final nuevas = listas.where((e) => e.id != id).toList();
    await _guardar(usuarioId, nuevas);
    return nuevas;
  }

  Future<void> _guardar(String usuarioId, List<ListaXtream> listas) =>
      _almacen.escribir(
        _clave(usuarioId),
        jsonEncode([
          for (final lista in listas)
            {
              'id': lista.id,
              'url': lista.url,
              'usuario': lista.usuario,
              'password': lista.password,
            },
        ]),
      );

  static ListaXtream _lista(int id, XtreamCredenciales credenciales) =>
      ListaXtream(
        id: id,
        nombre: '',
        proveedor: null,
        estado: null,
        url: credenciales.url,
        usuario: credenciales.usuario,
        password: credenciales.password,
      );
}
