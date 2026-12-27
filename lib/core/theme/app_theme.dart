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
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55)),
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
        titleTextStyle: textTheme.titleSmall,
        subtitleTextStyle: textTheme.bodySmall,
        selectedTileColor: scheme.primaryContainer,
        selectedColor: scheme.onPrimaryContainer,
        iconColor: scheme.onSurfaceVariant,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: scheme.surface,
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: SegmentedButton.styleFrom(
          selectedBackgroundColor: scheme.primary,
          selectedForegroundColor: scheme.onPrimary,
          backgroundColor: scheme.surfaceContainer,
          side: BorderSide(color: scheme.outlineVariant),
          textStyle: textTheme.labelMedium,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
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
            primary: const Color(0xFFFFA99E),
            onPrimary: const Color(0xFF511621),
            primaryContainer: const Color(0xFF592933),
            onPrimaryContainer: const Color(0xFFFFDAD4),
            secondaryContainer: const Color(0xFF493039),
            onSecondaryContainer: const Color(0xFFFFDDD9),
            tertiary: const Color(0xFF7DD3C0),
            surface: const Color(0xFF211F24),
            surfaceContainerLowest: AppColors.darkBackground,
            surfaceContainerLow: const Color(0xFF211F24),
            surfaceContainer: const Color(0xFF28252A),
            surfaceContainerHigh: const Color(0xFF322E35),
            surfaceContainerHighest: const Color(0xFF423C43),
            onSurface: const Color(0xFFF9F2EC),
            onSurfaceVariant: const Color(0xFFC7BCC0),
            outline: const Color(0xFF96898D),
            outlineVariant: const Color(0xFF39343B),
            surfaceTint: Colors.transparent,
            inverseSurface: const Color(0xFFF9F2EC),
            onInverseSurface: const Color(0xFF28252A),
          )
        : generated.copyWith(
            primary: AppColors.primary,
            onPrimary: Colors.white,
            primaryContainer: const Color(0xFFFFDDD7),
            onPrimaryContainer: const Color(0xFF681C2A),
            secondaryContainer: const Color(0xFFF6DFDC),
            onSecondaryContainer: const Color(0xFF602938),
            tertiary: const Color(0xFF0F766E),
            surface: const Color(0xFFFFFFFF),
            surfaceContainerLowest: AppColors.lightBackground,
            surfaceContainerLow: const Color(0xFFFFFFFF),
            surfaceContainer: const Color(0xFFF2EDE9),
            surfaceContainerHigh: const Color(0xFFEFE7E4),
            surfaceContainerHighest: const Color(0xFFE8DEDA),
            onSurface: const Color(0xFF2A2226),
            onSurfaceVariant: const Color(0xFF685C60),
            outline: const Color(0xFF8A787D),
            outlineVariant: const Color(0xFFE9DFDB),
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
      backgroundColor: scheme.surfaceContainerLowest,
      foregroundColor: scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: textTheme.displayMedium,
      toolbarHeight: 68,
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
      height: 72,
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.primary,
      elevation: 0,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? textTheme.labelSmall?.copyWith(color: scheme.primary)
            : textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
      ),
      iconTheme: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? IconThemeData(color: scheme.onPrimary, size: 23)
            : IconThemeData(color: scheme.onSurfaceVariant, size: 24),
      ),
    );
  }

  static BottomSheetThemeData _bottomSheetTheme(ColorScheme scheme) {
    return BottomSheetThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: scheme.outline.withValues(alpha: .55),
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
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .55)),
        textStyle: textTheme.labelLarge,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(UiConstants.buttonBorderRadius),
        ),
      ),
    );
  }
}
