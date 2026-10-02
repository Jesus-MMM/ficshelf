import 'package:flutter/material.dart';
import '../theme/app_palette.dart';

/// Utilidades de contexto usadas por las pantallas.
///
/// Evita repetir `Theme.of(context)` y unifica la forma de mostrar mensajes
/// y hojas modales en toda la app.
extension ContextExtensions on BuildContext {
  ThemeData get theme => Theme.of(this);
  TextTheme get textTheme => Theme.of(this).textTheme;
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  /// Colores de dominio (estados, ratings, favoritos).
  AppPalette get palette => Theme.of(this).palette;

  MediaQueryData get mediaQuery => MediaQuery.of(this);
  Size get screenSize => MediaQuery.of(this).size;
  double get screenWidth => MediaQuery.of(this).size.width;
  double get screenHeight => MediaQuery.of(this).size.height;
  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;
  bool get isSmallScreen => MediaQuery.of(this).size.width < 360;
  bool get isWideScreen => MediaQuery.of(this).size.width >= 720;
  bool get isTablet => MediaQuery.of(this).size.width >= 600;
  double get statusBarHeight => MediaQuery.of(this).padding.top;
  double get bottomBarHeight => MediaQuery.of(this).padding.bottom;

  /// Factor de escalado de fuente del sistema.
  ///
  /// El lector lo aplica sobre su tamaño base para que el texto de los
  /// capítulos respete la accesibilidad del usuario.
  double get textScaleFactor => MediaQuery.textScalerOf(this).scale(1.0);

  /// Mensaje breve con el estilo del tema.
  void showSnackBar(
    String message, {
    bool isError = false,
    SnackBarAction? action,
  }) {
    final messenger = ScaffoldMessenger.of(this);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? colorScheme.error : null,
          action: action,
        ),
      );
  }
}
