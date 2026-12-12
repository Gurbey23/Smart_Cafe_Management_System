import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Design System renkleri (docs/ui-ux/DESIGN_SYSTEM.md) ve
/// Penpot'ta henüz olmayan sayaç/uyarı renkleri (görev dağılımı notu).
class AppColors {
  AppColors._();

  static const espresso = Color(0xFF493326);
  static const espressoDark = Color(0xFF35241B);
  static const caramel = Color(0xFFA67B5B);
  static const caramelLight = Color(0xFFEFE2D5);
  static const cream = Color(0xFFF8F4ED);
  static const white = Color(0xFFFFFFFF);
  static const sand = Color(0xFFE8DFD3);
  static const sandDark = Color(0xFFDFD3C3);
  static const ink = Color(0xFF292524);
  static const stone = Color(0xFF786B60);
  static const success = Color(0xFF32936F);
  static const border = Color(0xFFCBB7A3);

  static const vacantBg = Color(0xFFE7F5ED);
  static const vacantFg = Color(0xFF216647);
  static const occupiedBg = Color(0xFFFCEBE9);
  static const occupiedFg = Color(0xFFA32E2B);
  static const reservedBg = Color(0xFFE8F1FA);
  static const reservedFg = Color(0xFF24577F);

  // Sayaç ve uyarılar (güncel kurallar)
  static const amberBg = Color(0xFFFEF3C7);
  static const amberFg = Color(0xFFB45309);
  static const alertBg = Color(0xFFFEE2E2);
  static const alertFg = Color(0xFFB91C1C);
  static const copper = Color(0xFFB87333); // "+3 dk" butonu
}

class AppTheme {
  AppTheme._();

  /// Testlerde false yapılır: yazı tipleri ağdan indirilmez.
  static bool useGoogleFonts = true;

  static TextStyle _inter({double? fontSize, FontWeight? fontWeight}) => useGoogleFonts
      ? GoogleFonts.inter(fontSize: fontSize, fontWeight: fontWeight)
      : TextStyle(fontSize: fontSize, fontWeight: fontWeight);

  static ThemeData light() {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.espresso,
        primary: AppColors.espresso,
        onPrimary: AppColors.white,
        secondary: AppColors.caramel,
        surface: AppColors.cream,
        onSurface: AppColors.ink,
        error: AppColors.occupiedFg,
      ),
      scaffoldBackgroundColor: AppColors.cream,
    );

    final text = (useGoogleFonts
            ? GoogleFonts.interTextTheme(base.textTheme)
            : base.textTheme)
        .apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    );

    return base.copyWith(
      textTheme: text.copyWith(
        headlineLarge: display(28),
        headlineMedium: display(24),
        headlineSmall: display(20),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.cream,
        foregroundColor: AppColors.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        titleTextStyle: display(20),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.espresso,
          foregroundColor: AppColors.white,
          disabledBackgroundColor: AppColors.sand,
          disabledForegroundColor: AppColors.stone,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: _inter(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.ink,
          backgroundColor: AppColors.white,
          minimumSize: const Size.fromHeight(48),
          side: const BorderSide(color: AppColors.espresso),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: _inter(fontWeight: FontWeight.w600, fontSize: 15),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.ink,
          textStyle: _inter(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.cream,
        hintStyle: const TextStyle(color: AppColors.stone),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.sand),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.sand),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: AppColors.espresso, width: 1.5),
        ),
      ),
      dialogTheme: const DialogThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: AppColors.white,
        surfaceTintColor: Colors.transparent,
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.espressoDark,
      ),
    );
  }

  static TextStyle display(double size) {
    // Playfair varsayılan olarak eski stil rakam çizer ("o3"); düz rakam iste.
    const style = TextStyle(
      fontWeight: FontWeight.w700,
      color: AppColors.ink,
      fontFeatures: [FontFeature.liningFigures()],
    );
    return useGoogleFonts
        ? GoogleFonts.playfairDisplay(textStyle: style, fontSize: size)
        : style.copyWith(fontSize: size, fontFamily: 'serif');
  }
}
