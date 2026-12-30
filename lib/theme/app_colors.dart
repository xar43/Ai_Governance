import 'package:flutter/material.dart';

class AppColors {
  // --- Government Blue (Primary) ---
  static const Color govBlue = Color(0xFF003DA5);
  static const Color govBlueDark = Color(0xFF002060);
  static const Color govBlueSecondary = Color(0xFF0052CC);
  static const Color govBlueLight = Color(0xFFE3F2FD);

  // --- Status Colors ---
  static const Color success = Color(0xFF27AE60);
  static const Color successLight = Color(0xFFE8F5E9);
  static const Color warning = Color(0xFFE67E22);
  static const Color warningLight = Color(0xFFFEF5E7);
  static const Color error = Color(0xFFE74C3C);
  static const Color errorLight = Color(0xFFFADBD8);

  // --- Saffron (Ceremonial / Achievement) ---
  static const Color saffron = Color(0xFFFF9933);
  static const Color indiaGreen = Color(0xFF138808);

  // --- Neutral Greys ---
  static const Color neutralGrey = Color(0xFF5A6C7D);
  static const Color lightGrey = Color(0xFFECEFF1);
  static const Color borderLight = Color(0xFFD0D7DE);
  static const Color rowAlt = Color(0xFFF8F9FA);

  // --- Text (Light Mode) ---
  static const Color darkText = Color(0xFF1A1A1A);
  static const Color secondaryText = Color(0xFF5A6C7D);
  static const Color mutedText = Color(0xFF94A3B8);

  // --- Backgrounds (Light) ---
  static const Color bgLight = Color(0xFFF5F7FA);
  static const Color surfaceLight = Color(0xFFFFFFFF);

  // --- Backgrounds (Dark) ---
  static const Color bgDark = Color(0xFF0D1117);
  static const Color surfaceDark = Color(0xFF161B22);
  static const Color surfaceDark2 = Color(0xFF21262D);
  static const Color borderDark = Color(0xFF30363D);

  // --- Text (Dark Mode) ---
  static const Color darkModeText = Color(0xFFE6EDF3);
  static const Color darkModeSecondaryText = Color(0xFF8B949E);

  // --- Home Screen & Header Theming ---
  static const Color headerNavy = Color(0xFF191B66);
  static const Color headerNavyGradientEnd = Color(0xFF3949AB);
  static const Color cardDark = Color(0xFF1E293B);
  static const Color surfaceDarkSlate = Color(0xFF0F172A);
  static const Color chipDark = Color(0xFF2C3E50);

  // --- Aliases for backward compatibility ---
  static const Color primaryDark = govBlue;
  static const Color primaryBlack = Color(0xFF000000);
  static const Color primaryWhite = Color(0xFFFFFFFF);
  static const Color accentRed = error;
  static const Color accentGreen = success;
  static const Color accentBlue = govBlueSecondary;
  static const Color textPrimary = darkText;
  static const Color textSecondary = secondaryText;
  static const Color textMuted = mutedText;
  static const Color bgLight2 = rowAlt;
  static const Color bgDark2 = surfaceDark2;
  static const Color borderDark2 = borderDark;
}
