import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:google_fonts/google_fonts.dart';

class AppColors {
  static bool _lightMode = false;

  static set lightMode(bool value) => _lightMode = value;

  static Color get primaryBg =>
      _lightMode ? const Color(0xFFF4F7FC) : const Color(0xFF071426);
  static Color get secondaryBg =>
      _lightMode ? const Color(0xFFEAF0F8) : const Color(0xFF0D1E36);
  static Color get cardBg =>
      _lightMode ? Colors.white : const Color(0xFF122B4B);
  static Color get elevatedCard =>
      _lightMode ? const Color(0xFFF1F5FA) : const Color(0xFF172F50);
  static const Color primaryBlue = Color(0xFF1677FF);
  static const Color accentCyan = Color(0xFF00CFFF);
  static const Color accentOrange = Color(0xFFFF9D00);
  static const Color success = Color(0xFF20C997);
  static const Color warning = Color(0xFFFFB020);
  static const Color danger = Color(0xFFFF4D5E);
  static Color get textPrimary =>
      _lightMode ? const Color(0xFF17253B) : const Color(0xFFFFFFFF);
  static Color get textSecondary =>
      _lightMode ? const Color(0xFF50627A) : const Color(0xFFA9BBD0);
  static Color get textMuted =>
      _lightMode ? const Color(0xFF6E7F96) : const Color(0xFF71859E);
  static const Color border = Color(0xFF243F60);
}

class AppTextStyles {
  static TextStyle get pageTitle => GoogleFonts.inter(
        fontSize: 24.sp,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get sectionTitle => GoogleFonts.inter(
        fontSize: 18.sp,
        fontWeight: FontWeight.w700,
      );

  static TextStyle get title => GoogleFonts.inter(
        fontSize: 16.sp,
        fontWeight: FontWeight.w600,
      );

  static TextStyle get body => GoogleFonts.inter(
        fontSize: 14.sp,
      );

  static TextStyle get caption => GoogleFonts.inter(
        fontSize: 12.sp,
      );
}

class AppTheme {
  static ThemeData get darkTheme => _buildTheme(Brightness.dark);
  static ThemeData get lightTheme => _buildTheme(Brightness.light);

  static ThemeData _buildTheme(Brightness brightness) {
    final previousMode = AppColors._lightMode;
    final dark = brightness == Brightness.dark;
    AppColors.lightMode = !dark;
    final base = dark ? ThemeData.dark() : ThemeData.light();
    final theme = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      scaffoldBackgroundColor: AppColors.primaryBg,
      primaryColor: AppColors.primaryBlue,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: AppColors.primaryBlue,
        secondary: AppColors.accentCyan,
        surface: AppColors.cardBg,
        error: AppColors.danger,
        onPrimary: Colors.white,
        onSecondary: dark ? Colors.black : Colors.white,
        onSurface: AppColors.textPrimary,
        onError: Colors.white,
      ),
      textTheme: GoogleFonts.interTextTheme(
        base.textTheme.apply(
          bodyColor: AppColors.textPrimary,
          displayColor: AppColors.textPrimary,
        ),
      ).copyWith(
        displayLarge: AppTextStyles.pageTitle,
        displayMedium: AppTextStyles.pageTitle,
        displaySmall: AppTextStyles.sectionTitle,
        headlineLarge: AppTextStyles.pageTitle,
        headlineMedium: AppTextStyles.sectionTitle,
        headlineSmall: AppTextStyles.title,
        titleLarge: AppTextStyles.title,
        titleMedium: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
        titleSmall: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600),
        bodyLarge: AppTextStyles.body,
        bodyMedium: AppTextStyles.body,
        bodySmall: AppTextStyles.caption,
        labelLarge: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
        labelMedium: AppTextStyles.caption,
        labelSmall: AppTextStyles.caption,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.primaryBg,
        foregroundColor: AppColors.textPrimary,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: GoogleFonts.inter(
          color: AppColors.textPrimary,
          fontSize: 20.sp,
          fontWeight: FontWeight.w700,
        ),
        iconTheme: IconThemeData(color: AppColors.textPrimary),
      ),
      cardColor: AppColors.cardBg,
      cardTheme: CardThemeData(
        color: AppColors.cardBg,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16.r)),
          side: BorderSide(
              color: dark ? AppColors.border : const Color(0xFFD7E0EC)),
        ),
      ),
      dividerColor: AppColors.border,
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.secondaryBg,
        hintStyle: TextStyle(color: AppColors.textMuted),
        labelStyle: TextStyle(color: AppColors.textSecondary),
        prefixIconColor: AppColors.textSecondary,
        suffixIconColor: AppColors.textSecondary,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(
              color: dark ? AppColors.border : const Color(0xFFD7E0EC)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(
              color: dark ? AppColors.border : const Color(0xFFD7E0EC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14.r),
          borderSide: BorderSide(color: AppColors.primaryBlue, width: 1.5.w),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primaryBlue,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: Size.fromHeight(52.h.clamp(48.0, 56.0).toDouble()),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
          textStyle: GoogleFonts.inter(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accentCyan,
          side: BorderSide(
              color: dark ? AppColors.border : const Color(0xFFD7E0EC)),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: AppColors.accentCyan),
      ),
      iconTheme: IconThemeData(color: AppColors.textSecondary),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18.r)),
          side: BorderSide(
              color: dark ? AppColors.border : const Color(0xFFD7E0EC)),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.elevatedCard,
        contentTextStyle: TextStyle(color: AppColors.textPrimary),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.accentCyan,
        linearTrackColor: AppColors.border,
      ),
    );
    AppColors.lightMode = previousMode;
    return theme;
  }
}
