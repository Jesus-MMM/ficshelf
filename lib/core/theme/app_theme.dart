import 'package:flutter/material.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/services.dart';
import 'app_palette.dart';
import 'colors.dart';
import 'typography.dart';
import '../constants/ui_constants.dart';

/// Tema único de la aplicación.
///
/// Todo el aspecto de la UI sale de aquí: un [ColorScheme] derivado de una
/// única semilla, una escala tipográfica compartida y los temas de componente
/// de Material 3. Los widgets no declaran colores ni `fontSize` sueltos.
class AppTheme {
  AppTheme._();

  static ThemeData get lightTheme => _build(Brightness.light);

  static ThemeData get darkTheme => _build(Brightness.dark);

  static ThemeData forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? darkTheme : lightTheme;

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = _colorScheme(brightness);
    final textTheme = AppTypography.build(scheme);
    final palette = isDark ? AppPalette.dark : AppPalette.light;

    // `FlexThemeData` aporta la base de Material 3 con radios coherentes; los
    // `copyWith` de abajo son la fuente de verdad de los componentes que
    // importan en la lectura (barras, tarjetas, campos, botones).
    final base = isDark
        ? FlexThemeData.dark(
            colorScheme: scheme,
            scaffoldBackground: AppColors.darkBackground,
            useMaterial3: true,
            textTheme: textTheme,
            subThemesData: _subThemes,
          )
        : FlexThemeData.light(
            colorScheme: scheme,
            scaffoldBackground: AppColors.lightBackground,
            useMaterial3: true,
            textTheme: textTheme,
            subThemesData: _subThemes,
          );

    return base.copyWith(
      brightness: brightness,
      textTheme: textTheme,
      colorScheme: scheme,
      extensions: <ThemeExtension<dynamic>>[palette],
      appBarTheme: _appBarTheme(scheme, textTheme, brightness),
      cardTheme: CardThemeData(
        color: scheme.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.cardBorderRadius),
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(
        color: scheme.onSurfaceVariant,
        size: UiConstants.iconSize,
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        minVerticalPadding: 10,
        iconColor: scheme.onSurfaceVariant,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.primaryContainer,
        side: BorderSide.none,
        labelStyle: textTheme.labelMedium,
        secondaryLabelStyle: textTheme.labelMedium?.copyWith(
          color: scheme.onPrimaryContainer,
        ),
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      ),
      inputDecorationTheme: _inputTheme(scheme, textTheme),
      navigationBarTheme: _navigationBarTheme(scheme, textTheme),
      bottomSheetTheme: _bottomSheetTheme(scheme),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.dialogBorderRadius),
        ),
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: textTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.buttonBorderRadius),
        ),
        insetPadding: const EdgeInsets.all(16),
      ),
      filledButtonTheme: _filledButtonTheme(textTheme),
      outlinedButtonTheme: _outlinedButtonTheme(scheme, textTheme),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, UiConstants.minTapTarget),
          textStyle: textTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(UiConstants.buttonBorderRadius),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size(
            UiConstants.minTapTarget,
            UiConstants.minTapTarget,
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        elevation: 0,
        focusElevation: 0,
        hoverElevation: 0,
        highlightElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            UiConstants.buttonBorderRadius + 4,
          ),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: 0.12),
        trackHeight: 4,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.onPrimary
              : scheme.outline,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? scheme.primary
              : scheme.surfaceContainerHighest,
        ),
      ),
      tooltipTheme: TooltipThemeData(
        waitDuration: const Duration(milliseconds: 500),
        textStyle: textTheme.bodySmall?.copyWith(
          color: scheme.onInverseSurface,
        ),
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(UiConstants.smallBorderRadius),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
    );
  }

  static const FlexSubThemesData _subThemes = FlexSubThemesData(
    cardRadius: UiConstants.cardBorderRadius,
    cardElevation: 0,
    chipRadius: UiConstants.chipBorderRadius,
    inputDecoratorRadius: UiConstants.inputBorderRadius,
    dialogRadius: UiConstants.dialogBorderRadius,
    bottomSheetRadius: UiConstants.sheetBorderRadius,
  );

  /// Escala neutra de superficies: el acento de marca se reserva para acciones
  /// y no tiñe el fondo de toda la pantalla (importante en modo claro).
  static ColorScheme _colorScheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final generated = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
      dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
    );

    return isDark
        ? generated.copyWith(
            primary: const Color(0xFFA5B4FC),
            onPrimary: const Color(0xFF1E1B4B),
            primaryContainer: const Color(0xFF2B2A63),
            onPrimaryContainer: const Color(0xFFDDE0FF),
            secondaryContainer: const Color(0xFF2B2A4A),
            onSecondaryContainer: const Color(0xFFE2DFFF),
            tertiary: const Color(0xFF7DD3C0),
            surface: const Color(0xFF171A20),
            surfaceContainerLowest: AppColors.darkBackground,
            surfaceContainerLow: const Color(0xFF13161B),
            surfaceContainer: const Color(0xFF1B1F26),
            surfaceContainerHigh: const Color(0xFF232830),
            surfaceContainerHighest: const Color(0xFF2C323C),
            onSurface: const Color(0xFFE6E8ED),
            onSurfaceVariant: const Color(0xFFA7AEBA),
            outline: const Color(0xFF59606C),
            outlineVariant: const Color(0xFF2E343E),
            surfaceTint: Colors.transparent,
            inverseSurface: const Color(0xFFE6E8ED),
            onInverseSurface: const Color(0xFF1B1F26),
          )
        : generated.copyWith(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFE3E1FF),
            onPrimaryContainer: const Color(0xFF1B1A6B),
            secondaryContainer: const Color(0xFFE7E4FF),
            onSecondaryContainer: const Color(0xFF241F6B),
            tertiary: const Color(0xFF0F766E),
            surface: const Color(0xFFFFFFFF),
            surfaceContainerLowest: Colors.white,
            surfaceContainerLow: const Color(0xFFFBFBFD),
            surfaceContainer: const Color(0xFFF4F4F7),
            surfaceContainerHigh: const Color(0xFFEDEDF2),
            surfaceContainerHighest: const Color(0xFFE5E6EC),
            onSurface: const Color(0xFF1B1B1F),
            onSurfaceVariant: const Color(0xFF5C6069),
            outline: const Color(0xFF7B8091),
            outlineVariant: const Color(0xFFE1E2E8),
            surfaceTint: Colors.transparent,
            inverseSurface: const Color(0xFF2A2D34),
            onInverseSurface: const Color(0xFFF2F2F5),
          );
  }

  static AppBarTheme _appBarTheme(
    ColorScheme scheme,
    TextTheme textTheme,
    Brightness brightness,
  ) {
    return AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.titleLarge,
      iconTheme: IconThemeData(
        color: scheme.onSurface,
        size: UiConstants.iconSize,
      ),
      systemOverlayStyle: brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    );
  }

  static InputDecorationTheme _inputTheme(
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(UiConstants.inputBorderRadius),
      borderSide: BorderSide(color: scheme.outlineVariant),
    );
    return InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainer,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
      border: border,
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
      errorBorder: border.copyWith(borderSide: BorderSide(color: scheme.error)),
      focusedErrorBorder: border.copyWith(
        borderSide: BorderSide(color: scheme.error, width: 1.5),
      ),
    );
  }

  static NavigationBarThemeData _navigationBarTheme(
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return NavigationBarThemeData(
      height: 68,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primaryContainer,
      elevation: 0,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? textTheme.labelMedium?.copyWith(color: scheme.onSurface)
            : textTheme.labelMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? IconThemeData(color: scheme.onPrimaryContainer, size: 24)
            : IconThemeData(color: scheme.onSurfaceVariant, size: 24),
      ),
    );
  }

  static BottomSheetThemeData _bottomSheetTheme(ColorScheme scheme) {
    return BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: scheme.surface,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(UiConstants.sheetBorderRadius),
        ),
      ),
    );
  }

  static FilledButtonThemeData _filledButtonTheme(TextTheme textTheme) {
    return FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, UiConstants.minTapTarget),
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.buttonBorderRadius),
        ),
      ),
    );
  }

  static OutlinedButtonThemeData _outlinedButtonTheme(
    ColorScheme scheme,
    TextTheme textTheme,
  ) {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(64, UiConstants.minTapTarget),
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.buttonBorderRadius),
        ),
      ),
    );
  }
}
