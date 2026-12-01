import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config.dart';

class ActualizacionesService {
  Future<Object?> cargar() async {
    try {
      final respuesta = await http
          .get(
            Config.actualizacionesUrl,
            headers: {'Cache-Control': 'no-cache'},
          )
          .timeout(const Duration(seconds: 10));
      if (respuesta.statusCode != 200) return null;
      return jsonDecode(respuesta.body);
    } catch (_) {
      return null;
    }
  }
}

class AvisoActualizacion {
  const AvisoActualizacion({
    required this.version,
    required this.mensaje,
    required this.enlace,
  });

  final String version;
  final String mensaje;
  final Uri enlace;

  static AvisoActualizacion? desdeConfiguracion(
    Object? configuracion, {
    required String plataforma,
    required String versionActual,
    required int compilacionActual,
  }) {
    if (configuracion is! Map) return null;
    final datos = configuracion[plataforma];
    if (datos is! Map) return null;

    final version = (datos['version'] ?? '').toString().trim();
    final compilacion = int.tryParse((datos['build'] ?? '').toString());
    final enlace = Uri.tryParse((datos['url'] ?? '').toString().trim());
    final versionNueva = _compararVersiones(version, versionActual);
    if (versionNueva == null ||
        versionNueva < 0 ||
        (versionNueva == 0 &&
            (compilacion == null || compilacion <= compilacionActual)) ||
        enlace == null ||
        enlace.scheme != 'https' ||
        enlace.host.isEmpty) {
      return null;
    }

    final mensaje = (datos['mensaje'] ?? '').toString().trim();
    return AvisoActualizacion(
      version: version,
      mensaje: mensaje.isEmpty ? 'Hay una nueva versión disponible.' : mensaje,
      enlace: enlace,
    );
  }

  static int? _compararVersiones(String nueva, String actual) {
    final partesNuevas = nueva.split('.').map(int.tryParse).toList();
    final partesActuales = actual.split('.').map(int.tryParse).toList();
    if (partesNuevas.isEmpty ||
        partesActuales.isEmpty ||
        partesNuevas.any((parte) => parte == null) ||
        partesActuales.any((parte) => parte == null)) {
      return null;
    }
    final largo = partesNuevas.length > partesActuales.length
        ? partesNuevas.length
        : partesActuales.length;
    for (var i = 0; i < largo; i++) {
      final siguiente = i < partesNuevas.length ? partesNuevas[i]! : 0;
      final instalado = i < partesActuales.length ? partesActuales[i]! : 0;
      if (siguiente != instalado) return siguiente.compareTo(instalado);
    }
    return 0;
  }
}
