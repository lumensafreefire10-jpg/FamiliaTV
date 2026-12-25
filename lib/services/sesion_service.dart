import 'package:shared_preferences/shared_preferences.dart';

/// Cómo se está usando la app en este equipo.
enum ModoSesion {
  /// Sin cuenta ni invitado: se muestra el login.
  ninguno,

  /// Cuenta de Supabase: acceso validado con `validar_acceso`.
  cuenta,

  /// Invitado: listas propias del equipo, sin control de acceso de Supabase.
  invitado,
}

/// Recuerda si la última vez se entró como invitado (`shared_preferences`).
class SesionService {
  static const claveInvitado = 'modo_invitado';

  ModoSesion modo = ModoSesion.ninguno;

  bool get esInvitado => modo == ModoSesion.invitado;

  Future<bool> invitadoGuardado() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(claveInvitado) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> usarInvitado() => _cambiar(ModoSesion.invitado);

  /// Iniciar sesión con una cuenta desactiva el modo invitado.
  Future<void> usarCuenta() => _cambiar(ModoSesion.cuenta);

  Future<void> salir() => _cambiar(ModoSesion.ninguno);

  Future<void> _cambiar(ModoSesion nuevo) async {
    modo = nuevo;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (nuevo == ModoSesion.invitado) {
        await prefs.setBool(claveInvitado, true);
      } else {
        await prefs.remove(claveInvitado);
      }
    } catch (_) {
      // Si no se puede guardar, el modo sigue vigente en esta ejecución.
    }
  }
}
