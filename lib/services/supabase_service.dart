import 'package:supabase_flutter/supabase_flutter.dart';
import '../config.dart';
import '../models.dart';
import 'plataforma.dart';

class SupabaseService {
  SupabaseClient get client => Supabase.instance.client;

  String get usuario => (client.auth.currentUser?.email ?? '').split('@').first;
  bool get tieneSesion => client.auth.currentSession != null;

  Future<void> ingresar(String usuario, String clave) async {
    await client.auth.signInWithPassword(
      email: '${usuario.trim().toLowerCase()}@${Config.dominioLogin}',
      password: clave,
    );
  }

  Future<void> salir() => client.auth.signOut();

  Future<Contacto?> contactoPublico() async {
    try {
      final json = await client
          .from('configuracion')
          .select('whatsapp, mensaje_bloqueo')
          .eq('id', 1)
          .single();
      return Contacto.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  Future<Object> validar() async {
    final equipo = await Plataforma.equipo();
    final result = await client.rpc(
      'validar_acceso',
      params: {'p_device_id': equipo.id, 'p_modelo': equipo.modelo},
    );
    if (result is! Map) {
      throw const FormatException('Respuesta de acceso inválida.');
    }
    final json = Map<String, dynamic>.from(result);
    if (json['ok'] == true) return Acceso.fromJson(json);
    return Rechazo.fromJson(json);
  }

  bool esSesionExpirada(Object error) {
    if (client.auth.currentSession == null) return true;
    final value = error.toString().toLowerCase();
    return value.contains('invalid refresh token') ||
        value.contains('refresh token not found') ||
        value.contains('jwt expired') ||
        value.contains('invalid jwt') ||
        value.contains('pgrst301') ||
        value.contains('user not found');
  }
}
