String texto(dynamic value) => value == null ? '' : value.toString();

bool esAdultoXtream(Object? valor) {
  if (valor is bool) return valor;
  if (valor is num) return valor == 1;
  if (valor is String) {
    final normalizado = valor.trim().toLowerCase();
    return normalizado == '1' || normalizado == 'true';
  }
  return false;
}

String fechaPeru(String? iso) {
  final date = DateTime.tryParse(iso ?? '');
  if (date == null) return iso ?? '';
  return '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class Contacto {
  const Contacto({
    required this.whatsapp,
    required this.mensaje,
    this.nombre = '',
  });
  final String whatsapp;
  final String mensaje;
  final String nombre;

  factory Contacto.fromJson(Map<String, dynamic>? json) => Contacto(
    whatsapp: texto(json?['whatsapp']).replaceAll(RegExp(r'\D'), ''),
    mensaje: texto(json?['mensaje'] ?? json?['mensaje_bloqueo']),
    nombre: texto(json?['nombre']),
  );
}

class XtreamCredenciales {
  const XtreamCredenciales(this.url, this.usuario, this.password);
  final String url;
  final String usuario;
  final String password;

  factory XtreamCredenciales.fromJson(Map<String, dynamic> json) =>
      XtreamCredenciales(
        texto(json['url']).replaceAll(RegExp(r'/+$'), ''),
        texto(json['usuario']),
        texto(json['password']),
      );

  @override
  bool operator ==(Object other) =>
      other is XtreamCredenciales &&
      other.url == url &&
      other.usuario == usuario &&
      other.password == password;

  @override
  int get hashCode => Object.hash(url, usuario, password);
}

/// Tipo de lista: las cuentas solo usan Xtream; el modo invitado también M3U.
enum TipoLista { xtream, m3u }

class ListaXtream {
  const ListaXtream({
    required this.id,
    required this.nombre,
    required this.proveedor,
    required this.estado,
    required this.url,
    required this.usuario,
    required this.password,
    this.tipo = TipoLista.xtream,
    this.vence,
  });
  final int id;
  final String nombre;
  final String? proveedor;
  final String? estado;
  final String url;
  final String usuario;
  final String password;
  final TipoLista tipo;

  /// Fecha ISO (aaaa-mm-dd) de vencimiento informada por Xtream, si existe.
  final String? vence;

  XtreamCredenciales get credenciales =>
      XtreamCredenciales(url, usuario, password);

  factory ListaXtream.fromJson(Map<String, dynamic> json) => ListaXtream(
    id: int.tryParse(texto(json['id'])) ?? 0,
    nombre: texto(json['nombre']),
    proveedor: texto(json['proveedor']).trim().isEmpty
        ? null
        : texto(json['proveedor']).trim(),
    estado: texto(json['estado']).trim().isEmpty
        ? null
        : texto(json['estado']).trim(),
    url: texto(json['url']).replaceAll(RegExp(r'/+$'), ''),
    usuario: texto(json['usuario']),
    password: texto(json['password']),
  );
}

class Acceso {
  const Acceso({
    required this.nombre,
    required this.vence,
    required this.diasRestantes,
    required this.diasAviso,
    required this.contacto,
    required this.listas,
    required this.ocultarAdultos,
    required this.palabrasAdultos,
  });
  final String nombre;
  final String vence;
  final int diasRestantes;
  final int diasAviso;
  final Contacto contacto;
  final List<ListaXtream> listas;
  final bool ocultarAdultos;
  final List<String>? palabrasAdultos;

  XtreamCredenciales get xtream => listas.first.credenciales;

  factory Acceso.fromJson(Map<String, dynamic> json) {
    final raw = json['listas'];
    final listas = raw is List
        ? raw
              .whereType<Map>()
              .map((e) => ListaXtream.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <ListaXtream>[];
    if (raw == null && listas.isEmpty && json['xtream'] is Map) {
      listas.add(
        ListaXtream.fromJson(Map<String, dynamic>.from(json['xtream'] as Map)),
      );
    }
    if (listas.isEmpty) {
      throw const FormatException('No hay listas disponibles.');
    }
    return Acceso(
      nombre: texto(json['nombre']),
      vence: texto(json['vence']),
      diasRestantes: int.tryParse(texto(json['dias_restantes'])) ?? 0,
      diasAviso: int.tryParse(texto(json['dias_aviso'])) ?? 3,
      contacto: Contacto.fromJson(json['contacto'] as Map<String, dynamic>?),
      listas: listas,
      ocultarAdultos: json['ocultar_adultos'] is bool
          ? json['ocultar_adultos'] as bool
          : true,
      palabrasAdultos: json['palabras_adultos'] is List
          ? (json['palabras_adultos'] as List).map(texto).toList()
          : null,
    );
  }
}

class Rechazo {
  const Rechazo({
    required this.motivo,
    required this.nombre,
    required this.vencio,
    required this.max,
    required this.contacto,
  });
  final String motivo;
  final String nombre;
  final String vencio;
  final int? max;
  final Contacto contacto;

  factory Rechazo.fromJson(Map<String, dynamic> json) => Rechazo(
    motivo: texto(json['motivo']),
    nombre: texto(json['nombre']),
    vencio: texto(json['vencio']),
    max: int.tryParse(texto(json['max'])),
    contacto: Contacto.fromJson(json['contacto'] as Map<String, dynamic>?),
  );

  String get titulo => switch (motivo) {
    'sin_activar' => 'Tu cuenta aún no está activada',
    'vencido' => 'Tu cuenta venció',
    'suspendido' => 'Tu cuenta está suspendida',
    'limite_dispositivos' => 'Límite de equipos alcanzado',
    'sin_lista' || 'lista_inactiva' => 'Tu cuenta no tiene canales asignados',
    _ => 'No tienes acceso',
  };

  String get detalle => switch (motivo) {
    'sin_activar' => 'Ya tienes usuario, pero falta que activen tu cuenta.',
    'vencido' =>
      vencio.isEmpty
          ? 'Tu acceso terminó. Renueva tu mes para seguir viendo.'
          : 'Tu acceso terminó el ${fechaPeru(vencio)}. Renueva tu mes para seguir viendo.',
    'suspendido' => 'Tu acceso fue pausado temporalmente.',
    'limite_dispositivos' =>
      max == null
          ? 'El límite de equipos de tu plan ya está ocupado. Pide que liberen uno si cambiaste de celular.'
          : 'Tu plan permite $max equipo(s) y ya están ocupados. Pide que liberen uno si cambiaste de celular.',
    'sin_lista' || 'lista_inactiva' =>
      'Tu cuenta está activa, pero falta asignarle una lista de canales.',
    _ => 'Tu cuenta no está habilitada.',
  };

  String get pedido => switch (motivo) {
    'sin_activar' => 'activar mi cuenta',
    'vencido' => 'renovar mi mes',
    'suspendido' => 'reactivar mi cuenta',
    'limite_dispositivos' => 'liberar un equipo de mi cuenta',
    'sin_lista' || 'lista_inactiva' => 'que me asignen una lista',
    _ => 'revisar mi cuenta',
  };
}

class Categoria {
  const Categoria(this.id, this.nombre);
  final String id;
  final String nombre;
  factory Categoria.fromJson(Map<String, dynamic> json) => Categoria(
    texto(json['category_id']).trim(),
    texto(json['category_name']).trim(),
  );
}

class StreamItem {
  const StreamItem({
    required this.id,
    required this.nombre,
    required this.imagen,
    required this.categoriaId,
    required this.extension,
    required this.rating,
    this.agregado = 0,
    this.isAdult = false,
  });
  final String id;
  final String nombre;
  final String? imagen;
  final String categoriaId;
  final String extension;
  final String? rating;
  final int agregado;
  final bool isAdult;

  factory StreamItem.fromJson(Map<String, dynamic> json) {
    final rawImage = texto(json['stream_icon']).trim();
    final uri = Uri.tryParse(rawImage);
    final ext = texto(json['container_extension']).trim();
    final rawRating = texto(json['rating']).trim();
    return StreamItem(
      id: texto(json['stream_id']),
      nombre: texto(json['name']).trim(),
      imagen: (uri?.scheme == 'http' || uri?.scheme == 'https')
          ? rawImage
          : null,
      categoriaId: texto(json['category_id']).trim(),
      extension: ext.isEmpty ? 'mp4' : ext,
      rating: rawRating.isEmpty || rawRating == '0' || rawRating == 'null'
          ? null
          : rawRating,
      agregado:
          int.tryParse(texto(json['added'] ?? json['last_modified'])) ?? 0,
      isAdult: esAdultoXtream(json['is_adult']),
    );
  }

  factory StreamItem.fromSerieJson(Map<String, dynamic> json) {
    final rawImage = texto(json['cover']).trim();
    final uri = Uri.tryParse(rawImage);
    final rawRating = texto(json['rating']).trim();
    return StreamItem(
      id: texto(json['series_id']),
      nombre: texto(json['name']).trim(),
      imagen: (uri?.scheme == 'http' || uri?.scheme == 'https')
          ? rawImage
          : null,
      categoriaId: texto(json['category_id']).trim(),
      extension: '',
      rating: rawRating.isEmpty || rawRating == '0' || rawRating == 'null'
          ? null
          : rawRating,
      agregado:
          int.tryParse(texto(json['last_modified'] ?? json['added'])) ?? 0,
      isAdult: esAdultoXtream(json['is_adult']),
    );
  }
}

class Episodio {
  const Episodio({
    required this.id,
    required this.titulo,
    required this.temporada,
    required this.numero,
    required this.extension,
    this.imagen,
  });
  final String id;
  final String titulo;
  final int temporada;
  final int numero;
  final String extension;
  final String? imagen;

  factory Episodio.fromJson(Map<String, dynamic> json, int temporada) {
    final info = json['info'];
    final rawImage = info is Map ? texto(info['movie_image']) : '';
    final uri = Uri.tryParse(rawImage);
    final extension = texto(json['container_extension']);
    return Episodio(
      id: texto(json['id']),
      titulo: texto(json['title']).trim(),
      temporada: temporada,
      numero: int.tryParse(texto(json['episode_num'])) ?? 0,
      extension: extension.isEmpty ? 'mp4' : extension,
      imagen: (uri?.scheme == 'http' || uri?.scheme == 'https')
          ? rawImage
          : null,
    );
  }

  String get etiqueta =>
      'T${temporada.toString().padLeft(2, '0')} · E${numero.toString().padLeft(2, '0')}';
}
