import 'dart:io';
import 'package:android_id/android_id.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

class Plataforma {
  static final _info = DeviceInfoPlugin();

  static Future<({String id, String modelo})> equipo() async {
    if (Platform.isAndroid) {
      final id = await const AndroidId().getId();
      final info = await _info.androidInfo;
      if (id == null || id.isEmpty) {
        throw StateError('No se pudo identificar este equipo.');
      }
      return (id: id, modelo: '${info.brand} ${info.model}'.trim());
    }
    if (Platform.isWindows) {
      final info = await _info.windowsInfo;
      if (info.deviceId.isEmpty) {
        throw StateError('No se pudo identificar esta PC.');
      }
      return (id: info.deviceId, modelo: 'PC ${info.computerName}');
    }
    throw UnsupportedError('Esta plataforma no está disponible.');
  }

  static Future<void> iniciarVentana() async {
    if (!Platform.isWindows) return;
    await windowManager.ensureInitialized();
    const options = WindowOptions(
      size: Size(1280, 800),
      minimumSize: Size(900, 600),
      center: true,
      title: 'Familia TV',
    );
    await windowManager.waitUntilReadyToShow(options, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  static Future<void> entrarReproductor() async {
    if (Platform.isAndroid) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else if (Platform.isWindows) {
      await windowManager.setFullScreen(true);
    }
  }

  static Future<void> salirReproductor() async {
    if (Platform.isAndroid) {
      await SystemChrome.setPreferredOrientations(DeviceOrientation.values);
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } else if (Platform.isWindows) {
      await windowManager.setFullScreen(false);
    }
  }

  static Future<void> alternarPantallaCompleta() async {
    if (Platform.isWindows) {
      await windowManager.setFullScreen(!await windowManager.isFullScreen());
    }
  }
}
