/// Tokens de diseño compartidos: formas, espaciado, objetivos táctiles,
/// límites de contenido y duraciones de animación.
///
/// Los widgets deben tomar de aquí (o del `Theme`) en vez de escribir números
/// sueltos, para que la interfaz se comporte igual en todas las pantallas.
class UiConstants {
  UiConstants._();

  // Formas -------------------------------------------------------------------
  static const double smallBorderRadius = 12;
  static const double buttonBorderRadius = 14;
  static const double inputBorderRadius = 12;
  static const double cardBorderRadius = 18;
  static const double dialogBorderRadius = 22;
  static const double sheetBorderRadius = 26;
  static const double chipBorderRadius = 20;

  // Espaciado ----------------------------------------------------------------
  static const double spaceXxs = 2;
  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 12;
  static const double spaceLg = 16;
  static const double spaceXl = 24;
  static const double spaceXxl = 32;

  /// Padding horizontal de las páginas.
  static const double pagePadding = spaceLg;

  /// Padding de las tarjetas.
  static const double cardPadding = spaceLg;

  /// Separación vertical entre secciones de una página.
  static const double sectionPadding = spaceXl;

  static const double listPadding = spaceMd;

  // Icones y objetivos táctiles ----------------------------------------------
  static const double iconSize = 24;
  static const double smallIconSize = 18;
  static const double largeIconSize = 32;

  /// Altura mínima de un control táctil (recomendación de Material).
  static const double minTapTarget = 48;

  // Límites de contenido -----------------------------------------------------
  /// Ancho máximo del texto de lectura. Evita líneas demasiado largas en
  /// tablets y en horizontal.
  static const double maxReadingWidth = 680;

  /// Ancho máximo de las listas y tarjetas en pantallas grandes.
  static const double maxContentWidth = 720;

  static const double maxCardWidth = 400;

  /// Ancho de las tarjetas de los carruseles horizontales (Inicio).
  static const double railCardWidth = 156;

  static const int gridCrossAxisCount = 2;

  // Lector -------------------------------------------------------------------
  static const double readerMinFontSize = 13;
  static const double readerMaxFontSize = 30;
  static const double readerDefaultFontSize = 16;
  static const double readerMinLineHeight = 1.2;
  static const double readerMaxLineHeight = 2.2;
  static const double readerMinMargin = 12;
  static const double readerMaxMargin = 40;
  static const double readerDefaultMargin = 20;

  /// Velocidad de lectura usada para estimar el tiempo restante.
  static const int readerWordsPerMinute = 220;

  /// Cada cuánto se persiste el progreso de lectura mientras se hace scroll.
  static const Duration readerProgressSaveInterval = Duration(seconds: 3);

  // Animaciones --------------------------------------------------------------
  static const Duration animationDuration = Duration(milliseconds: 300);
  static const Duration fastAnimationDuration = Duration(milliseconds: 150);
  static const Duration pageTransitionDuration = Duration(milliseconds: 320);
}
