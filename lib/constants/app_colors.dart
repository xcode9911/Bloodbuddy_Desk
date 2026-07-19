import 'package:flutter/material.dart';
import 'web_theme.dart';

class AppColors {
  // Primary colors
  static const Color primary = WebTheme.primary;
  static const Color primaryDark = WebTheme.primaryDark;
  static const Color primaryLight = WebTheme.primaryLight;

  // Backgrounds
  static const Color background = WebTheme.background;
  static const Color cardBackground = WebTheme.card;
  static const Color inputBackground = WebTheme.inputBackground;

  // Text
  static const Color textPrimary = WebTheme.foreground;
  static const Color textSecondary = WebTheme.mutedForeground;
  static const Color textHint = WebTheme.mutedForeground;

  // Decorative
  static const Color decorativeBlob1 = WebTheme.primary;
  static const Color decorativeBlob2 = WebTheme.primaryLight;
  static const Color decorativeBorder = WebTheme.primaryDark;

  // Status
  static const Color error = WebTheme.error;
  static const Color success = WebTheme.success;

  // Shadows
  static const Color shadow = Color(0x1A000000);
}
