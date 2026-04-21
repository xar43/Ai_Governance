import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  static TextTheme get lightTextTheme {
    return GoogleFonts.robotoTextTheme().copyWith(
      displayLarge: GoogleFonts.roboto(fontWeight: FontWeight.w700, fontSize: 32, color: AppColors.darkText, height: 1.3),
      displayMedium: GoogleFonts.roboto(fontWeight: FontWeight.w600, fontSize: 24, color: AppColors.darkText, height: 1.3),
      headlineLarge: GoogleFonts.roboto(fontWeight: FontWeight.w600, fontSize: 18, color: AppColors.darkText, height: 1.3),
      titleLarge: GoogleFonts.roboto(fontWeight: FontWeight.w600, fontSize: 16, color: AppColors.darkText, height: 1.4),
      titleMedium: GoogleFonts.roboto(fontWeight: FontWeight.w500, fontSize: 15, color: AppColors.darkText),
      bodyLarge: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 15, color: AppColors.darkText, height: 1.6),
      bodyMedium: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 15, color: AppColors.secondaryText, height: 1.6),
      labelLarge: GoogleFonts.roboto(fontWeight: FontWeight.w500, fontSize: 13, color: AppColors.darkText),
      labelSmall: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 12, color: AppColors.secondaryText, height: 1.4),
    );
  }

  static TextTheme get darkTextTheme {
    return GoogleFonts.robotoTextTheme().copyWith(
      displayLarge: GoogleFonts.roboto(fontWeight: FontWeight.w700, fontSize: 32, color: AppColors.darkModeText, height: 1.3),
      displayMedium: GoogleFonts.roboto(fontWeight: FontWeight.w600, fontSize: 24, color: AppColors.darkModeText, height: 1.3),
      headlineLarge: GoogleFonts.roboto(fontWeight: FontWeight.w600, fontSize: 18, color: AppColors.darkModeText, height: 1.3),
      titleLarge: GoogleFonts.roboto(fontWeight: FontWeight.w600, fontSize: 16, color: AppColors.darkModeText, height: 1.4),
      titleMedium: GoogleFonts.roboto(fontWeight: FontWeight.w500, fontSize: 15, color: AppColors.darkModeText),
      bodyLarge: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 15, color: AppColors.darkModeText, height: 1.6),
      bodyMedium: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 15, color: AppColors.darkModeSecondaryText, height: 1.6),
      labelLarge: GoogleFonts.roboto(fontWeight: FontWeight.w500, fontSize: 13, color: AppColors.darkModeText),
      labelSmall: GoogleFonts.inter(fontWeight: FontWeight.w400, fontSize: 12, color: AppColors.darkModeSecondaryText, height: 1.4),
    );
  }
}
