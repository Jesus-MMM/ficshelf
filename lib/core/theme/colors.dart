import 'package:flutter/material.dart';

/// Tokens de color de la aplicación.
///
/// Sólo viven aquí los tonos que NO dependen del modo claro/oscuro: color de
/// marca, estados semánticos y fondos de las pantallas de entrada.
///
/// Todo lo que depende del modo (superficies, texto, bordes, divisiones) se
/// deriva del [ColorScheme] del tema, y los colores de dominio (ratings de AO3,
/// papeles del lector) se leen a través de `AppPalette`, una `ThemeExtension`.
/// Así ningún widget necesita escribir `Color(0xFF...)`.
class AppColors {
  AppColors._();

  /// Color de marca. Única fuente de "acento" en toda la app.
  static const Color primary = Color(0xFF4F46E5);

  /// Rosa reservado semánticamente para favoritos. No se usa como acento.
  static const Color favorite = Color(0xFFE11D48);

  // Estados ------------------------------------------------------------------
  static const Color success = Color(0xFF15803D);
  static const Color warning = Color(0xFFB45309);
  static const Color error = Color(0xFFDC2626);
  static const Color info = Color(0xFF2563EB);

  // Identidad de secciones ----------------------------------------------------
  //
  // Tonos con significado fijo (no dependen del modo claro/oscuro) para que
  // cada estantería de la biblioteca sea reconocible de un vistazo. El rosa
  // sigue reservado a favoritos.
  static const Color reading = Color(0xFF2563EB);
  static const Color planning = Color(0xFF0F766E);
  static const Color paused = Color(0xFFC2410C);
  static const Color dropped = Color(0xFF6B7280);

  // Fondos base --------------------------------------------------------------
  static const Color darkBackground = Color(0xFF0F1115);
  static const Color lightBackground = Color(0xFFF7F7F9);
}
