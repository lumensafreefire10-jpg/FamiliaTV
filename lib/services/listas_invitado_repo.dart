import 'dart:convert';
import '../models.dart';
import 'listas_personales_service.dart';

/// Datos locales del modo invitado.
class DatosInvitado {
  const DatosInvitado({
    required this.listas,
    required this.elegida,
    required this.ocultarAdultos,
  });
  final List<ListaXtream> listas;
  final int? elegida;
  final bool ocultarAdultos;
}

/// Guarda las listas del modo invitado solo en este equipo, en el almacén
/// seguro (`flutter_secure_storage`). Nunca se envían a Supabase.
class ListasInvitadoRepo {
  ListasInvitadoRepo({AlmacenListasPersonales? almacen})
    : _almacen = almacen ?? almacenSeguroListas;

  final AlmacenListasPersonales _almacen;
  Future<void> _cola = Future.value();

  static const clave = 'familia_tv_listas_invitado';

  Future<DatosInvitado> cargar() async {
    final raw = await _almacen.leer(clave);
    if (raw == null || raw.isEmpty) {
      return const DatosInvitado(
        listas: [],
        elegida: null,
        ocultarAdultos: true,
      );
    }
    final data = jsonDecode(raw);
    if (data is! Map) {
      throw const FormatException('Listas guardadas inválidas.');
    }
    final ids = <int>{};
    final listas = <ListaXtream>[];
    final entradas = data['listas'];
    if (entradas is List) {
      for (final entrada in entradas.whereType<Map>()) {
        final lista = _leerLista(Map<String, dynamic>.from(entrada));
        if (lista != null && ids.add(lista.id)) listas.add(lista);
      }
    }
    return DatosInvitado(
      listas: listas,
      elegida: int.tryParse(texto(data['elegida'])),
      ocultarAdultos: data['ocultar_adultos'] is bool
          ? data['ocultar_adultos'] as bool
          : true,
    );
  }

  /// Agrega la lista (si su `id` es 0 o menor) o reemplaza la que tiene el
  /// mismo `id`. Devuelve la lista guardada y todas las listas.
  Future<({ListaXtream lista, List<ListaXtream> todas})> guardar(
    ListaXtream lista,
  ) => _enCola(() async {
    final datos = await cargar();
    if (datos.listas.any((e) => e.id != lista.id && mismaLista(e, lista))) {
      throw const FormatException('Esta lista ya está agregada.');
    }
    final nueva = lista.id > 0 && datos.listas.any((e) => e.id == lista.id)
        ? lista
        : _conId(
            lista,
            datos.listas.fold<int>(0, (a, e) => e.id > a ? e.id : a) + 1,
          );
    final todas = [
      for (final e in datos.listas) e.id == nueva.id ? nueva : e,
      if (!datos.listas.any((e) => e.id == nueva.id)) nueva,
    ];
    await _escribir(
      DatosInvitado(
        listas: todas,
        elegida: datos.elegida,
        ocultarAdultos: datos.ocultarAdultos,
      ),
    );
    return (lista: nueva, todas: todas);
  });

  Future<List<ListaXtream>> eliminar(int id) => _enCola(() async {
    final datos = await cargar();
    final todas = datos.listas.where((e) => e.id != id).toList();
    await _escribir(
      DatosInvitado(
        listas: todas,
        elegida: datos.elegida == id ? null : datos.elegida,
        ocultarAdultos: datos.ocultarAdultos,
      ),
    );
    return todas;
  });

  Future<void> elegir(int id) => _enCola(() async {
    final datos = await cargar();
    await _escribir(
      DatosInvitado(
        listas: datos.listas,
        elegida: id,
        ocultarAdultos: datos.ocultarAdultos,
      ),
    );
  });

  Future<void> guardarOcultarAdultos(bool ocultar) => _enCola(() async {
    final datos = await cargar();
    await _escribir(
      DatosInvitado(
        listas: datos.listas,
        elegida: datos.elegida,
        ocultarAdultos: ocultar,
      ),
    );
  });

  /// Borra todas las listas del invitado; conserva el interruptor de adultos.
  Future<void> borrarTodo() => _enCola(() async {
    bool ocultar = true;
    try {
      ocultar = (await cargar()).ocultarAdultos;
    } catch (_) {}
    await _escribir(
      DatosInvitado(listas: const [], elegida: null, ocultarAdultos: ocultar),
    );
  });

  static bool mismaLista(ListaXtream a, ListaXtream b) =>
      a.tipo == b.tipo &&
      a.url == b.url &&
      a.usuario == b.usuario &&
      a.password == b.password;

  Future<T> _enCola<T>(Future<T> Function() accion) {
    final resultado = _cola.then((_) => accion());
    _cola = resultado.then((_) {}, onError: (Object _) {});
    return resultado;
  }

  Future<void> _escribir(DatosInvitado datos) => _almacen.escribir(
    clave,
    jsonEncode({
      'listas': [
        for (final lista in datos.listas)
          {
            'id': lista.id,
            'tipo': lista.tipo.name,
            'nombre': lista.nombre,
            'url': lista.url,
            'usuario': lista.usuario,
            'password': lista.password,
            'estado': lista.estado,
            'vence': lista.vence,
          },
      ],
      'elegida': datos.elegida,
      'ocultar_adultos': datos.ocultarAdultos,
    }),
  );

  static ListaXtream? _leerLista(Map<String, dynamic> json) {
    final id = int.tryParse(texto(json['id']));
    if (id == null || id <= 0) return null;
    final tipo = json['tipo'] == TipoLista.m3u.name
        ? TipoLista.m3u
        : TipoLista.xtream;
    final nombre = texto(json['nombre']).trim();
    final estado = texto(json['estado']).trim();
    final vence = texto(json['vence']).trim();
    try {
      if (tipo == TipoLista.m3u) {
        final url = texto(json['url']).trim();
        final uri = Uri.tryParse(url);
        if (uri == null ||
            (uri.scheme != 'http' && uri.scheme != 'https') ||
            uri.host.isEmpty) {
          return null;
        }
        return ListaXtream(
          id: id,
          nombre: nombre,
          proveedor: null,
          estado: null,
          url: url,
          usuario: '',
          password: '',
          tipo: TipoLista.m3u,
        );
      }
      final credenciales = ListasPersonalesService.validarCredenciales(
        texto(json['url']),
        texto(json['usuario']),
        texto(json['password']),
      );
      return ListaXtream(
        id: id,
        nombre: nombre,
        proveedor: null,
        estado: estado.isEmpty ? null : estado,
        url: credenciales.url,
        usuario: credenciales.usuario,
        password: credenciales.password,
        vence: vence.isEmpty ? null : vence,
      );
    } on FormatException {
      // Se omite solo la entrada dañada.
      return null;
    }
  }

  static ListaXtream _conId(ListaXtream lista, int id) => ListaXtream(
    id: id,
    nombre: lista.nombre,
    proveedor: lista.proveedor,
    estado: lista.estado,
    url: lista.url,
    usuario: lista.usuario,
    password: lista.password,
    tipo: lista.tipo,
    vence: lista.vence,
  );
}
