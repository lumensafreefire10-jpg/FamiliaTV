import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models.dart';
import 'plataforma.dart';

class OtroEquipo {
  const OtroEquipo({required this.modelo, required this.contenido});
  final String modelo;
  final String? contenido;

  factory OtroEquipo.fromJson(Map<String, dynamic> json) => OtroEquipo(
    modelo: texto(json['modelo']).trim(),
    contenido: texto(json['contenido']).trim().isEmpty
        ? null
        : texto(json['contenido']).trim(),
  );
}

class RespuestaSesionEquipo {
  const RespuestaSesionEquipo({
    required this.ok,
    required this.motivo,
    required this.otros,
    this.desplazados = 0,
  });
  final bool ok;
  final String? motivo;
  final List<OtroEquipo> otros;
  final int desplazados;

  factory RespuestaSesionEquipo.fromJson(Object? raw) {
    if (raw is! Map) {
      throw const FormatException('Respuesta de sesión inválida.');
    }
    final json = Map<String, dynamic>.from(raw);
    final otros = json['otros'];
    return RespuestaSesionEquipo(
      ok: json['ok'] == true,
      motivo: json['ok'] == true ? null : texto(json['motivo']),
      desplazados: int.tryParse(texto(json['desplazados'])) ?? 0,
      otros: otros is List
          ? otros
                .whereType<Map>()
                .map((e) => OtroEquipo.fromJson(Map<String, dynamic>.from(e)))
                .toList()
          : const [],
    );
  }

  RespuestaSesionEquipo conModelo(String modelo) => modelo.trim().isEmpty
      ? this
      : RespuestaSesionEquipo(
          ok: ok,
          motivo: motivo,
          otros: [
            OtroEquipo(
              modelo: modelo.trim(),
              contenido: otros.isEmpty ? null : otros.first.contenido,
            ),
            ...otros.skip(1),
          ],
          desplazados: desplazados,
        );
}

class SesionEquipoService {
  SesionEquipoService(this.client);
  final SupabaseClient client;
  Future<({String id, String modelo})>? _equipo;
  RealtimeChannel? _canal;
  String? _usuarioCanal;

  Future<({String id, String modelo})> get equipo async {
    try {
      return await (_equipo ??= Plataforma.equipo());
    } catch (_) {
      _equipo = null;
      rethrow;
    }
  }

  Future<String> get idEquipo async => (await equipo).id;

  void escucharDesplazamientos(
    void Function(Map<String, dynamic> payload) alDesplazar,
  ) {
    final usuarioId = client.auth.currentUser?.id;
    if (usuarioId == null || usuarioId.isEmpty) return;
    if (_canal != null && _usuarioCanal == usuarioId) return;
    dejarDeEscuchar();
    try {
      final canal = client.channel('cuenta-$usuarioId');
      _canal = canal;
      _usuarioCanal = usuarioId;
      canal
          .onBroadcast(
            event: 'desplazado',
            callback: (evento) {
              if (!identical(_canal, canal)) return;
              final datos = evento['payload'];
              alDesplazar(
                datos is Map ? Map<String, dynamic>.from(datos) : evento,
              );
            },
          )
          .subscribe((estado, _) {
            if (!identical(_canal, canal)) return;
            if (estado == RealtimeSubscribeStatus.channelError ||
                estado == RealtimeSubscribeStatus.timedOut ||
                estado == RealtimeSubscribeStatus.closed) {
              dejarDeEscuchar();
            }
          });
    } catch (_) {
      dejarDeEscuchar();
    }
  }

  void dejarDeEscuchar() {
    final canal = _canal;
    _canal = null;
    _usuarioCanal = null;
    if (canal != null) {
      unawaited(client.removeChannel(canal).then((_) {}, onError: (_) {}));
    }
  }

  Future<void> avisarDesplazamiento() async {
    final canal = _canal;
    if (canal == null) return;
    try {
      final actual = await equipo;
      if (!identical(_canal, canal)) return;
      await canal
          .sendBroadcastMessage(
            event: 'desplazado',
            payload: {'por': actual.id, 'modelo': actual.modelo},
          )
          .timeout(const Duration(seconds: 4));
    } catch (_) {
      // Realtime es inmediato cuando está disponible; latido es el respaldo.
    }
  }

  Future<RespuestaSesionEquipo?> confirmarAviso(
    Map<String, dynamic> payload,
  ) async {
    if (texto(payload['por']).trim() == await idEquipo) return null;
    final respuesta = await latido(null);
    if (respuesta.motivo != 'desplazado') return respuesta;
    return respuesta.conModelo(texto(payload['modelo']));
  }

  Future<RespuestaSesionEquipo> iniciar({bool forzar = false}) async {
    final raw = await client
        .rpc(
          'iniciar_reproduccion',
          params: {'p_device_id': await idEquipo, 'p_forzar': forzar},
        )
        .timeout(const Duration(seconds: 10));
    return RespuestaSesionEquipo.fromJson(raw);
  }

  Future<RespuestaSesionEquipo> latido(String? contenido) async {
    final raw = await client
        .rpc(
          'latido',
          params: {'p_device_id': await idEquipo, 'p_contenido': contenido},
        )
        .timeout(const Duration(seconds: 10));
    return RespuestaSesionEquipo.fromJson(raw);
  }

  Future<void> detener() async {
    await client
        .rpc('detener_reproduccion', params: {'p_device_id': await idEquipo})
        .timeout(const Duration(seconds: 8));
  }
}
