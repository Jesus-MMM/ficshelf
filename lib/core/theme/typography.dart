import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Familias tipográficas disponibles en el lector.
///
/// Se guardan como strings en `SettingsEntity.readerFontFamily` (campo ya
/// existente), por lo que los valores son parte de la persistencia.
class ReaderFonts {
  ReaderFonts._();

  static const String serif = 'serif';
  static const String sans = 'sans';
  static const String system = 'system';

  static const List<({String value, String label})> options = [
    (value: serif, label: 'Serif'),
    (value: sans, label: 'Sans'),
    (value: system, label: 'System'),
  ];

  static String labelFor(String? value) {
    for (final option in options) {
      if (option.value == value) return option.label;
    }
    return 'System';
  }

  /// Nombre de la familia a aplicar al texto del capítulo.
  ///
  /// `null` significa "la tipografía por defecto de la plataforma", que es lo
  /// que corresponde a [system].
  static String? familyFor(String? value) {
    switch (value) {
      case serif:
        return GoogleFonts.lora().fontFamily;
      case sans:
        return GoogleFonts.inter().fontFamily;
      case system:
      case null:
        return null;
      default:
        // Cualquier valor desconocido (o un nombre de familia guardado por una
        // versión anterior) se trata como tipografía del sistema.
        return null;
    }
  }
}

/// Escala tipográfica de la interfaz.
///
/// Dos familias con trabajo definido: una serif de display para títulos
/// (obras, portada) y una sans para todo lo demás. Los tamaños, pesos e
/// interlineados están aquí; los colores los aplica el `ColorScheme`.
class AppTypography {
  AppTypography._();

  /// Estilo serif de display, para títulos destacados fuera de la escala
  /// estándar (portadas, cifras grandes, cabeceras de capítulo).
  static TextStyle display({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    required Color color,
    double height = 1.15,
  }) => GoogleFonts.playfairDisplay(
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    height: height,
  );

  static TextTheme build(ColorScheme scheme) {
    final base = scheme.brightness == Brightness.dark
        ? Typography.material2021().white
        : Typography.material2021().black;

    final sans = GoogleFonts.interTextTheme(base);
    final serif = GoogleFonts.playfairDisplayTextTheme(base);

    final textTheme = sans.copyWith(
      // Títulos de obra / cifras destacadas: serif para dar carácter de
      // "libro" sin-satir.
      displayLarge: serif.displayLarge?.copyWith(
        fontSize: 34,
        fontWeight: FontWeight.w700,
        height: 1.18,
      ),
      displayMedium: serif.displayMedium?.copyWith(
        fontSize: 28,
        fontWeight: FontWeight.w700,
        height: 1.2,
      ),
      displaySmall: serif.displaySmall?.copyWith(
        fontSize: 24,
        fontWeight: FontWeight.w600,
        height: 1.25,
      ),
      headlineMedium: serif.headlineMedium?.copyWith(
        fontSize: 22,
        fontWeight: FontWeight.w600,
        height: 1.28,
      ),
      headlineSmall: sans.headlineSmall?.copyWith(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      titleLarge: sans.titleLarge?.copyWith(
        fontSize: 19,
        fontWeight: FontWeight.w600,
        height: 1.3,
      ),
      titleMedium: sans.titleMedium?.copyWith(
        fontSize: 17,
        letterSpacing: -.3,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      titleSmall: sans.titleSmall?.copyWith(
        fontSize: 15,
        letterSpacing: -.18,
        fontWeight: FontWeight.w600,
        height: 1.35,
      ),
      bodyLarge: sans.bodyLarge?.copyWith(
        fontSize: 16,
        fontWeight: FontWeight.w400,
        height: 1.5,
      ),
      bodyMedium: sans.bodyMedium?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w400,
        height: 1.45,
      ),
      bodySmall: sans.bodySmall?.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        height: 1.4,
      ),
      labelLarge: sans.labelLarge?.copyWith(
        fontSize: 14.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
      labelMedium: sans.labelMedium?.copyWith(
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
      ),
      labelSmall: sans.labelSmall?.copyWith(
        fontSize: 11.5,
        fontWeight: FontWeight.w600,
        height: 1.2,
        letterSpacing: 0.05,
      ),
    );

    // Los colores salen del esquema: el texto principal sobre `onSurface` y
    // los roles secundarios sobre `onSurfaceVariant`.
    return textTheme
        .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
        .copyWith(
          bodySmall: textTheme.bodySmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
          labelSmall: textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        );
  }
}

/// Estilos del texto largo del lector.
///
/// Se separan de [AppTypography] porque el lector no hereda de la escala del
/// tema: su tamaño lo elige el usuario (y la escala de accesibilidad del
/// sistema), y sus colores vienen del papel, no del `ColorScheme`. Centralizar
/// aquí el interlineado y el peso evita que cada capítulo se componga a mano.
class ReaderTypography {
  ReaderTypography._();

  /// Título del capítulo: serif, con peso fuerte y sin 首 mayúsculas forzadas
  /// (el título es el queAO3 escribió, se respeta tal cual).
  static TextStyle chapterTitle({
    required double fontSize,
    required Color color,
    String? fontFamily,
    double textScale = 1,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: fontSize * textScale,
    height: 1.25,
    fontWeight: FontWeight.w700,
    color: color,
  );

  /// Texto del cuerpo del capítulo.
  static TextStyle body({
    required double fontSize,
    required double lineHeight,
    required Color color,
    String? fontFamily,
    double textScale = 1,
  }) => TextStyle(
    fontFamily: fontFamily,
    fontSize: fontSize * textScale,
    height: lineHeight,
    color: color,
  );

  /// Metadatos del capítulo (número, duración estimada).
  static TextStyle meta({
    required double fontSize,
    required Color color,
    double textScale = 1,
  }) => TextStyle(fontSize: fontSize * textScale, height: 1.3, color: color);
}
