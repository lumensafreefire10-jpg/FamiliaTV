import 'package:flutter/material.dart';

class Paleta {
  static const fondo = Color(0xFF0B0F17);
  static const tarjeta = Color(0xFF121826);
  static const tarjeta2 = Color(0xFF182032);
  static const borde = Color(0xFF243049);
  static const texto = Color(0xFFE7ECF5);
  static const tenue = Color(0xFF8A97B1);
  static const acento = Color(0xFFFF5A36);
  static const verde = Color(0xFF2ECC8F);
  static const ambar = Color(0xFFF5B83D);
  static const rojo = Color(0xFFFF4D6D);
  static const whatsapp = Color(0xFF25D366);
  static const turquesa = Color(0xFF4DD7C4);
}

ThemeData tema() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Paleta.fondo,
    colorScheme: const ColorScheme.dark(
      primary: Paleta.acento,
      surface: Paleta.tarjeta,
      onSurface: Paleta.texto,
      error: Paleta.rojo,
    ),
    cardColor: Paleta.tarjeta,
    appBarTheme: const AppBarTheme(
      backgroundColor: Paleta.fondo,
      foregroundColor: Paleta.texto,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Paleta.tarjeta2,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Paleta.borde),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Paleta.borde),
      ),
    ),
    cardTheme: CardThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      color: Paleta.tarjeta,
    ),
  );
}
