import 'package:flutter/material.dart';
import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:google_fonts/google_fonts.dart';
import 'colors.dart';

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme => FlexThemeData.dark(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.dark,
          surface: AppColors.darkSurface,
        ),
        scaffoldBackground: AppColors.darkBackground,
        useMaterial3: true,
        subThemesData: FlexSubThemesData(
          cardRadius: 16,
          cardElevation: 2,
          chipRadius: 20,
          inputDecoratorRadius: 12,
          dialogRadius: 20,
          bottomSheetRadius: 20,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.dark().textTheme).copyWith(
          displayLarge: GoogleFonts.playfairDisplay(
            fontSize: 34,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
          displayMedium: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
          titleLarge: GoogleFonts.inter(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          titleMedium: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
          bodyLarge: GoogleFonts.lora(
            fontSize: 16,
            fontWeight: FontWeight.normal,
            color: AppColors.textPrimary,
            height: 1.6,
          ),
          bodyMedium: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.normal,
            color: AppColors.textSecondary,
            height: 1.5,
          ),
          labelLarge: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      );

  static ThemeData get lightTheme => FlexThemeData.light(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: Brightness.light,
          surface: AppColors.lightSurface,
        ),
        scaffoldBackground: AppColors.lightBackground,
        useMaterial3: true,
        subThemesData: FlexSubThemesData(
          cardRadius: 16,
          cardElevation: 1,
          chipRadius: 20,
          inputDecoratorRadius: 12,
          dialogRadius: 20,
          bottomSheetRadius: 20,
        ),
        textTheme: GoogleFonts.interTextTheme(ThemeData.light().textTheme).copyWith(
          displayLarge: GoogleFonts.playfairDisplay(
            fontSize: 34,
            fontWeight: FontWeight.bold,
            color: AppColors.textLight,
          ),
          displayMedium: GoogleFonts.playfairDisplay(
            fontSize: 28,
            fontWeight: FontWeight.bold,
            color: AppColors.textLight,
          ),
          titleLarge: GoogleFonts.inter(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: AppColors.textLight,
          ),
          titleMedium: GoogleFonts.inter(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: AppColors.textLight,
          ),
          bodyLarge: GoogleFonts.lora(
            fontSize: 16,
            fontWeight: FontWeight.normal,
            color: AppColors.textLight,
            height: 1.6,
          ),
          bodyMedium: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.normal,
            color: AppColors.textLightSecondary,
            height: 1.5,
          ),
          labelLarge: GoogleFonts.inter(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      );

  static ThemeData get amoledTheme => darkTheme.copyWith(
        scaffoldBackgroundColor: AppColors.amoledBlack,
        extensions: const [ReaderThemeData(backgroundType: ReaderBackgroundType.amoled)],
      );

  static ThemeData get sepiaTheme => lightTheme.copyWith(
        scaffoldBackgroundColor: AppColors.sepiaBackground,
        extensions: const [ReaderThemeData(backgroundType: ReaderBackgroundType.sepia)],
      );
}

enum ReaderBackgroundType { white, sepia, dark, amoled, warm }

class ReaderThemeData extends ThemeExtension<ReaderThemeData> {
  final ReaderBackgroundType backgroundType;

  const ReaderThemeData({this.backgroundType = ReaderBackgroundType.white});

  @override
  ThemeExtension<ReaderThemeData> copyWith({ReaderBackgroundType? backgroundType}) {
    return ReaderThemeData(backgroundType: backgroundType ?? this.backgroundType);
  }

  @override
  ThemeExtension<ReaderThemeData> lerp(covariant ThemeExtension<ReaderThemeData>? other, double t) {
    if (other is! ReaderThemeData) return this;
    return ReaderThemeData(
      backgroundType: t < 0.5 ? backgroundType : other.backgroundType,
    );
  }

  Color get backgroundColor {
    switch (backgroundType) {
      case ReaderBackgroundType.white:
        return Colors.white;
      case ReaderBackgroundType.sepia:
        return const Color(0xFFF5E6C8);
      case ReaderBackgroundType.dark:
        return const Color(0xFF1A1A2E);
      case ReaderBackgroundType.amoled:
        return const Color(0xFF000000);
      case ReaderBackgroundType.warm:
        return const Color(0xFFFFF8E7);
    }
  }

  Color get textColor {
    switch (backgroundType) {
      case ReaderBackgroundType.white:
      case ReaderBackgroundType.sepia:
      case ReaderBackgroundType.warm:
        return const Color(0xFF1F2328);
      case ReaderBackgroundType.dark:
        return const Color(0xFFE6EDF3);
      case ReaderBackgroundType.amoled:
        return const Color(0xFFE6EDF3);
    }
  }
}
