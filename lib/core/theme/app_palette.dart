import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'colors.dart';

/// Clasificación de contenido de AO3 (el "rating" del work).
enum WorkRating { general, teen, mature, explicit, notRated }

/// Convierte el texto de rating que devuelve AO3 en un [WorkRating].
///
/// Acepta tanto el nombre completo ("General Audiences") como el código corto
/// ("T", "M", "E") que usa AO3 en algunos listados. Devuelve `null` sólo si el
/// work no declara rating.
WorkRating? parseWorkRating(String? raw) {
  if (raw == null) return null;
  final value = raw.trim().toLowerCase();
  if (value.isEmpty) return null;
  if (value.startsWith('general') || value == 'g') return WorkRating.general;
  if (value.startsWith('teen') || value == 't') return WorkRating.teen;
  if (value.startsWith('mature') || value == 'm') return WorkRating.mature;
  if (value.startsWith('explicit') || value == 'e') return WorkRating.explicit;
  return null;
}

/// Etiqueta corta y legible para un rating.
String workRatingLabel(String? raw) {
  final parsed = parseWorkRating(raw);
  if (parsed == null) return 'Not Rated';
  return switch (parsed) {
    WorkRating.general => 'General',
    WorkRating.teen => 'Teen',
    WorkRating.mature => 'Mature',
    WorkRating.explicit => 'Explicit',
    WorkRating.notRated => 'Not Rated',
  };
}

/// Fondo y texto del lector.
///
/// El lector no usa el [ColorScheme] de la app: tiene su propia superficie de
/// lectura (papel) que el usuario elige. Cada opción define los cuatro colores
/// que necesita el texto más los overlays del sistema, para que los iconos de
/// la barra de estado sean siempre legibles sobre ese fondo.
@immutable
class ReaderPaper {
  const ReaderPaper({
    required this.id,
    required this.label,
    required this.background,
    required this.text,
    required this.mutedText,
    required this.accent,
    required this.outline,
    required this.brightness,
  });

  /// Id estable, usado para persistir la preferencia.
  final String id;
  final String label;
  final Color background;
  final Color text;
  final Color mutedText;

  /// Acento para la barra de progreso y los controles del lector.
  final Color accent;

  /// Bordes y divisiones sobre este papel.
  final Color outline;

  /// Brillo efectivo del papel (no el del tema de la app).
  final Brightness brightness;

  /// Estilo de overlays del sistema para este papel.
  SystemUiOverlayStyle get overlayStyle => brightness == Brightness.dark
      ? SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: background,
          systemNavigationBarIconBrightness: Brightness.light,
        )
      : SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: background,
          systemNavigationBarIconBrightness: Brightness.dark,
        );
}

/// Ids de los papeles disponibles en el lector.
class ReaderPaperIds {
  ReaderPaperIds._();

  static const String paper = 'paper';
  static const String sepia = 'sepia';
  static const String dark = 'dark';
  static const String amoled = 'amoled';
}

/// Colores de dominio que el [ColorScheme] no puede expresar: estados, rating
/// de AO3, favoritos y los papeles del lector.
///
/// Se inyecta en el tema como `ThemeExtension`, de modo que los widgets leen
/// `context.palette` y nunca una constante suelta.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.success,
    required this.warning,
    required this.info,
    required this.favorite,
    required this.ratings,
    required this.papers,
  });

  final Color success;
  final Color warning;
  final Color info;

  /// Rosa de "favorito". Semántico: sólo favoritos.
  final Color favorite;

  /// Un color por [WorkRating], ajustado para mantener contraste en el fondo.
  final Map<WorkRating, Color> ratings;

  /// Papeles disponibles para el lector, en el orden en que se muestran.
  final List<ReaderPaper> papers;

  static const AppPalette light = AppPalette(
    success: AppColors.success,
    warning: AppColors.warning,
    info: AppColors.info,
    favorite: AppColors.favorite,
    ratings: <WorkRating, Color>{
      WorkRating.general: Color(0xFF15803D),
      WorkRating.teen: Color(0xFFB45309),
      WorkRating.mature: Color(0xFFDC2626),
      WorkRating.explicit: Color(0xFF9F1239),
      WorkRating.notRated: Color(0xFF6B7280),
    },
    papers: <ReaderPaper>[
      ReaderPaper(
        id: ReaderPaperIds.paper,
        label: 'Paper',
        background: Color(0xFFFFFFFF),
        text: Color(0xFF1B1B1F),
        mutedText: Color(0xFF5C6069),
        accent: AppColors.primary,
        outline: Color(0xFFE3E4E9),
        brightness: Brightness.light,
      ),
      ReaderPaper(
        id: ReaderPaperIds.sepia,
        label: 'Sepia',
        background: Color(0xFFF6ECD9),
        text: Color(0xFF2B2317),
        mutedText: Color(0xFF6C5C44),
        accent: Color(0xFF8A5A2B),
        outline: Color(0xFFE2D5B9),
        brightness: Brightness.light,
      ),
    ],
  );

  static const AppPalette dark = AppPalette(
    success: Color(0xFF4ADE80),
    warning: Color(0xFFFBBF24),
    info: Color(0xFF93C5FD),
    favorite: Color(0xFFFB7185),
    ratings: <WorkRating, Color>{
      WorkRating.general: Color(0xFF4ADE80),
      WorkRating.teen: Color(0xFFFBBF24),
      WorkRating.mature: Color(0xFFF87171),
      WorkRating.explicit: Color(0xFFFDA4AF),
      WorkRating.notRated: Color(0xFF9CA3AF),
    },
    papers: <ReaderPaper>[
      ReaderPaper(
        id: ReaderPaperIds.dark,
        label: 'Night',
        background: Color(0xFF14161A),
        text: Color(0xFFE7E9EE),
        mutedText: Color(0xFF9AA0AA),
        accent: Color(0xFFA5B4FC),
        outline: Color(0xFF262A32),
        brightness: Brightness.dark,
      ),
      ReaderPaper(
        id: ReaderPaperIds.amoled,
        label: 'AMOLED',
        background: Color(0xFF000000),
        text: Color(0xFFE7E9EE),
        mutedText: Color(0xFF9AA0AA),
        accent: Color(0xFFA5B4FC),
        outline: Color(0xFF1C1F24),
        brightness: Brightness.dark,
      ),
    ],
  );

  /// Los cuatro papeles, en el orden en que aparecen en los ajustes.
  List<ReaderPaper> get allPapers => <ReaderPaper>[
    ...light.papers,
    ...dark.papers,
  ];

  /// Resuelve el color de un rating de AO3 a partir de su texto.
  Color ratingColor(String? raw) =>
      ratings[parseWorkRating(raw) ?? WorkRating.notRated]!;

  @override
  AppPalette copyWith({
    Color? success,
    Color? warning,
    Color? info,
    Color? favorite,
    Map<WorkRating, Color>? ratings,
    List<ReaderPaper>? papers,
  }) => AppPalette(
    success: success ?? this.success,
    warning: warning ?? this.warning,
    info: info ?? this.info,
    favorite: favorite ?? this.favorite,
    ratings: ratings ?? this.ratings,
    papers: papers ?? this.papers,
  );

  @override
  AppPalette lerp(covariant ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    if (t < 0.5) return this;
    return AppPalette(
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      info: Color.lerp(info, other.info, t)!,
      favorite: Color.lerp(favorite, other.favorite, t)!,
      ratings: <WorkRating, Color>{
        for (final rating in WorkRating.values)
          rating: Color.lerp(ratings[rating]!, other.ratings[rating]!, t)!,
      },
      papers: t < 0.5 ? papers : other.papers,
    );
  }
}

/// Acceso corto a la paleta desde un contexto.
/// Acceso a la paleta desde un tema.
///
/// Para leerla desde un widget se usa `context.palette`, definido en
/// `core/extensions/context_extensions.dart`: mantener un único acceso evita
/// ambigüedad entre extensiones sobre `BuildContext`.
extension AppPaletteTheme on ThemeData {
  AppPalette get palette => extension<AppPalette>() ?? AppPalette.light;
}
